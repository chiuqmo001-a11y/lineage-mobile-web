// GameCanvas hook — renders the AOI grid + nearby entities on a 2D canvas.
// The camera always centres on the player (target). World-space coords
// from the server are converted to screen-space coords here so the
// player dot stays fixed in the middle of the canvas while the map
// scrolls underneath.

export default {
  mounted() {
    this.canvas = this.el
    this.ctx = this.canvas.getContext("2d")
    this.entities = {}
    this.resourceEngine = null
    this.resourceEngineError = null
    this.loadResourceEngine()
    this.viewWidth = this.canvas.width
    this.viewHeight = this.canvas.height

    // Camera state — defaults match mount position (player in centre).
    this.camera = { x: 512, y: 384 }

    // Hover state — id of the entity currently under the mouse cursor.
    // `null` means no hover. Updated by the mousemove listener and
    // re-rendered on every change.
    this.hoveredId = null
    this.mousePos = { x: -1, y: -1 }

    this.handleEvent("entities", ({entities}) => {
      this.entities = entities
      // Drop a stale hover if the entity walked away.
      if (this.hoveredId && !this.entities[this.hoveredId]) {
        this.hoveredId = null
      }
      this.render()
    })

    this.handleEvent("camera", ({x, y}) => {
      this.camera = { x, y }
      this.render()
    })

    this.handleEvent("tick", () => this.render())
    this.render()

    // ─── Mouse hover detection ────────────────────────────────────────
    // We resolve the mouse position against entity world-coords
    // ourselves rather than relying on DOM hit-testing, because
    // entities are drawn on a single canvas (DOM sees only the
    // <canvas> element). hit-radius is 18px (a little bigger than
    // the visual radius so small targets remain selectable).
    this.canvas.addEventListener("mousemove", (e) => {
      const rect = this.canvas.getBoundingClientRect()
      // Map the page-pixel coord into canvas-internal space.
      const scaleX = this.canvas.width / rect.width
      const scaleY = this.canvas.height / rect.height
      const localX = (e.clientX - rect.left) * scaleX
      const localY = (e.clientY - rect.top) * scaleY
      this.mousePos = { x: localX, y: localY }
      const hit = this.findEntityAt(localX, localY)
      const newId = hit ? hit.id : null
      if (newId !== this.hoveredId) {
        this.hoveredId = newId
        this.render()
      }
    })

    this.canvas.addEventListener("mouseleave", () => {
      if (this.hoveredId !== null) {
        this.hoveredId = null
        this.render()
      }
    })
  },

  // Load the compiled native Lineage resource decoder in the real game page.
  // Original client files are still user-supplied; this only initializes the parser.
  async loadResourceEngine() {
    try {
      const module = await import("/lineage-resource-probe/lineage-resources.js")
      const engine = await module.default({
        locateFile: (name) => "/lineage-resource-probe/" + name
      })
      this.resourceEngine = engine
      this.localResourceIndex = await this.restoreLocalResourceIndex(engine)
      // Resource restoration is asynchronous; repaint once the native map bitmap is ready.
      this.render()
      this.el.dispatchEvent(new CustomEvent("l1j:resource-engine-ready", {
        bubbles: true,
        detail: {
          ready: true,
          localArchiveCount: this.localResourceIndex.count,
          localEntryCount: this.localResourceIndex.entries,
          localMapReady: this.localResourceIndex.mapReady
        }
      }))
      console.info("[l1j] Native Lineage resource decoder initialized", this.localResourceIndex)
    } catch (error) {
      this.resourceEngineError = error
      console.warn("[l1j] Native resource decoder is not installed yet", error)
    }
  },


  async restoreLocalResourceIndex(engine) {
    try {
      const db = await new Promise((resolve, reject) => {
        const request = indexedDB.open("lineage-local-resources", 2);
        request.onupgradeneeded = () => {
          const d = request.result;
          if (!d.objectStoreNames.contains("archives")) d.createObjectStore("archives", { keyPath: "name" });
          if (!d.objectStoreNames.contains("settings")) d.createObjectStore("settings", { keyPath: "key" });
          if (!d.objectStoreNames.contains("maps")) d.createObjectStore("maps", { keyPath: "name" });
        };
        request.onsuccess = () => resolve(request.result);
        request.onerror = () => reject(request.error);
      });
      const read = (store, key) => new Promise((resolve, reject) => {
        const request = key === undefined
          ? db.transaction(store, "readonly").objectStore(store).getAll()
          : db.transaction(store, "readonly").objectStore(store).get(key);
        request.onsuccess = () => resolve(request.result);
        request.onerror = () => reject(request.error);
      });
      const records = await read("archives");
      const settings = await read("settings", "encrypted");
      const maps = await read("maps");
      let mapReady = false;
      if (maps.length) {
        const selectedMap = maps[maps.length - 1];
        const bytes = new Uint8Array(await selectedMap.blob.arrayBuffer());
        const ptr = engine._malloc(bytes.length);
        engine.HEAPU8.set(bytes, ptr);
        mapReady = !!engine._l1_s32_open(ptr, bytes.length, selectedMap.bx || 0, selectedMap.by || 0);
        engine._free(ptr);
        this.localMapInfo = { name: selectedMap.name, bx: selectedMap.bx, by: selectedMap.by };
      }
      let entries = 0;
      for (let i = 0; i < records.length; i++) {
        const [idx, pak] = await Promise.all([
          records[i].idx.arrayBuffer().then(b => new Uint8Array(b)),
          records[i].pak.arrayBuffer().then(b => new Uint8Array(b))
        ]);
        const ip = engine._malloc(idx.length), pp = engine._malloc(pak.length);
        engine.HEAPU8.set(idx, ip); engine.HEAPU8.set(pak, pp);
        try {
          entries = i === 0
            ? engine._l1_pak_open(ip, idx.length, pp, pak.length, settings?.value || 0)
            : engine._l1_pak_append(ip, idx.length, pp, pak.length, settings?.value || 0);
        } finally { engine._free(ip); engine._free(pp); }
      }
      db.close();
      const mapDrawn = mapReady ? await this.buildLocalMapBitmap(engine) : false;
      return { count: records.length, entries, mapReady, mapDrawn, mapTiles: this.localMapDrawnTiles || 0, map: this.localMapInfo || null };
    } catch (error) {
      console.warn("[l1j] Local resource restore failed", error);
      return { count: 0, entries: 0, error: error.message };
    }
  },

  async buildLocalMapBitmap(engine) {
    if (!this.localMapInfo || !engine._l1_s32_ground_count || !engine._l1_til_open) return false;
    const groups = new Map();
    const add = (packed, x, y, half, layer, base) => {
      if (packed === 0xFFFFFFFF) return;
      const set = packed >>> 8, tile = packed & 255;
      if (!groups.has(set)) groups.set(set, []);
      groups.get(set).push({ set, tile, x, y, half, layer, base });
    };
    const groundCount = engine._l1_s32_ground_count();
    for (let i = 0; i < groundCount; i++) {
      const cell = Math.floor(i / 2), half = i & 1;
      add(engine._l1_s32_ground_tile(i), cell % 64, Math.floor(cell / 64), half, 0, 0);
    }
    const objectCount = engine._l1_s32_object_tile_count();
    for (let i = 0; i < objectCount; i++) {
      const xh = engine._l1_s32_object_tile(i, 0);
      add(engine._l1_s32_object_tile(i, 4), Math.floor(xh / 2),
        engine._l1_s32_object_tile(i, 1), xh & 1,
        engine._l1_s32_object_tile(i, 2), engine._l1_s32_object_tile(i, 3));
    }
    if (!groundCount && !objectCount) return false;

    const decoded = new Map();
    const namePtr = engine._malloc(128);
    try {
      for (const [set, items] of groups) {
        const name = new TextEncoder().encode(set + ".til\0");
        engine.HEAPU8.set(name, namePtr);
        const entry = engine._l1_pak_find_name(namePtr);
        if (entry < 0) continue;
        const data = engine._l1_pak_entry_data(entry);
        const size = engine._l1_pak_entry_size(entry);
        if (!data || !size || !engine._l1_til_open(data, size)) continue;
        const seen = new Set();
        for (const item of items) {
          const key = item.set + ":" + item.tile + ":" + item.half;
          if (seen.has(key)) continue;
          seen.add(key);
          if (!engine._l1_til_decode(item.tile, item.half)) continue;
          const w = engine._l1_image_width(), h = engine._l1_image_height();
          const ptr = engine._l1_image_pixels();
          if (!w || !h || !ptr) continue;
          const pixels = new Uint8ClampedArray(w * h * 4);
          pixels.set(engine.HEAPU8.subarray(ptr, ptr + w * h * 4));
          const mode = engine._l1_til_blend_mode(item.tile);
          if (mode === 3) for (let p = 3; p < pixels.length; p += 4) pixels[p] = Math.round(pixels[p] * 0.5);
          decoded.set(key, { w, h, pixels, mode, ox: engine._l1_image_offset_x(), oy: engine._l1_image_offset_y() });
        }
      }
    } finally {
      engine._free(namePtr);
    }

    const mapCanvas = document.createElement("canvas");
    mapCanvas.width = 3072;
    mapCanvas.height = 1536;
    const mapCtx = mapCanvas.getContext("2d");
    if (!mapCtx) return false;
    mapCtx.imageSmoothingEnabled = false;
    const tileCanvas = document.createElement("canvas");
    const tileCtx = tileCanvas.getContext("2d");
    const cellDepth = (x, y, half, layer, sub) => {
      const sx = (x + y) * 24 + (half ? 24 : 0);
      const sy = (y - x) * 12;
      const row = Math.max(0, Math.min(1023, Math.floor(sy / 12) + 512));
      const col = Math.max(0, Math.min(1023, Math.floor(sx / 24) + 512));
      return (((row * 1024 + col) * 256 + Math.min(layer, 255)) * 16) + (sub & 15);
    };
    for (const item of groups.values()) {
      for (const tile of item) {
        tile.depth = tile.layer <= 15
          ? ((tile.layer + 1) * 2097152 + Math.max(0, (tile.y - tile.x) + (1 << 20)))
          : cellDepth(tile.x, tile.y, tile.half, tile.layer, 12);
      }
    }
    const all = [...groups.values()].flat().sort((a, b) => {
      const ag = a.layer > 15 ? 1 : 0, bg = b.layer > 15 ? 1 : 0;
      return ag - bg || a.depth - b.depth;
    });
    let drawn = 0;
    for (const item of all) {
      const tile = decoded.get(item.set + ":" + item.tile + ":" + item.half);
      if (!tile || tile.mode === 1) continue;
      tileCanvas.width = tile.w;
      tileCanvas.height = tile.h;
      tileCtx.putImageData(new ImageData(tile.pixels, tile.w, tile.h), 0, 0);
      mapCtx.globalCompositeOperation = ({ 0: "source-over", 2: "screen", 3: "source-over", 4: "multiply", 5: "lighter" })[tile.mode] || "source-over";
      mapCtx.globalAlpha = tile.mode === 3 ? 0.5 : 1;
      mapCtx.drawImage(tileCanvas,
        (item.x + item.y) * 24 + (item.half ? 24 : 0) + tile.ox,
        (item.y - item.x) * 12 + 768 + tile.oy);
      mapCtx.globalAlpha = 1;
      mapCtx.globalCompositeOperation = "source-over";
      drawn++;
    }
    if (!drawn) return false;
    this.localMapCanvas = mapCanvas;
    this.localMapDrawnTiles = drawn;
    return true;
  },

  // Find the entity (PC/NPC) under a canvas-local pixel coord.
  // Returns the entity object or null. Walks the same entity list
  // the renderer uses, with a generous hit-radius so the user
  // doesn't have to pixel-hunt.
  findEntityAt(localX, localY) {
    let best = null
    let bestDist = 18 * 18  // 18px hit radius
    for (const e of Object.values(this.entities || {})) {
      const [sx, sy] = this.toScreen(e.x, e.y)
      const dx = sx - localX
      const dy = sy - localY
      const d2 = dx * dx + dy * dy
      if (d2 < bestDist) {
        bestDist = d2
        best = e
      }
    }
    return best
  },

  updated() {
    this.viewWidth = this.canvas.width
    this.viewHeight = this.canvas.height
    this.render()
  },

  // Convert a world-space coord to screen-space using the camera.
  toScreen(wx, wy) {
    return [
      wx - this.camera.x + this.viewWidth / 2,
      wy - this.camera.y + this.viewHeight / 2
    ]
  },

  render() {
    const ctx = this.ctx
    if (!ctx) return

    // Background — tile pattern that fills the visible viewport,
    // offset by the camera position so it feels like the world
    // scrolls underneath.
    this.drawTileBackground(ctx)

    // Keep the procedural debug grid off the original Lineage map.
    if (!this.localMapCanvas) this.drawGrid(ctx)

    // Sort entities so PC (green) renders on top of NPCs.
    const list = Object.values(this.entities).sort((a, b) => {
      const order = { "#22c55e": 2, "#f97316": 1 }
      return (order[a.color] || 0) - (order[b.color] || 0)
    })

    for (const e of list) {
      this.drawEntity(ctx, e)
    }

    // Hover tooltip — last so it sits on top of every entity.
    if (this.hoveredId && this.entities[this.hoveredId]) {
      this.drawHoverTooltip(ctx, this.entities[this.hoveredId])
    }
  },

  // Draw a small name + id plate at the cursor when the user hovers
  // an entity. The plate follows the cursor with a 12px offset so it
  // doesn't sit underneath the pointer. Stays inside the canvas via
  // a simple clamp.
  drawHoverTooltip(ctx, e) {
    const label = e.name || e.id
    const idText = e.id
    const mx = this.mousePos.x + 14
    const my = this.mousePos.y + 14

    ctx.font = "bold 12px monospace"
    const labelW = ctx.measureText(label).width
    ctx.font = "10px monospace"
    const idW = ctx.measureText(idText).width
    const padX = 8
    const padY = 5
    const lineH = 14
    const boxW = Math.max(labelW, idW) + padX * 2
    const boxH = lineH * 2 + padY * 2 - 2

    // Clamp to canvas bounds so the tooltip never falls off-screen.
    const boxX = Math.max(4, Math.min(this.viewWidth - boxW - 4, mx))
    const boxY = Math.max(4, Math.min(this.viewHeight - boxH - 4, my))

    // Drop shadow
    ctx.fillStyle = "rgba(0, 0, 0, 0.45)"
    ctx.fillRect(boxX + 1, boxY + 2, boxW, boxH)
    // Background
    ctx.fillStyle = "rgba(20, 16, 12, 0.92)"
    ctx.fillRect(boxX, boxY, boxW, boxH)
    // Gold border
    ctx.strokeStyle = "rgba(218, 165, 32, 0.9)"
    ctx.lineWidth = 1
    ctx.strokeRect(boxX + 0.5, boxY + 0.5, boxW - 1, boxH - 1)

    // Name (yellow, larger)
    ctx.fillStyle = "#DAA520"
    ctx.font = "bold 12px monospace"
    ctx.textAlign = "left"
    ctx.textBaseline = "top"
    ctx.fillText(label, boxX + padX, boxY + padY)

    // id (lighter, smaller)
    ctx.fillStyle = "#E5C76B"
    ctx.font = "10px monospace"
    ctx.fillText(idText, boxX + padX, boxY + padY + lineH)
  },

  drawTileBackground(ctx) {
    const w = this.viewWidth
    const h = this.viewHeight

    if (this.localMapCanvas) {
      const x = 128 - this.camera.x + w / 2;
      const y = 192 - this.camera.y + h / 2;
      ctx.fillStyle = "#201b16";
      ctx.fillRect(0, 0, w, h);
      ctx.imageSmoothingEnabled = false;
      ctx.drawImage(this.localMapCanvas, x, y, 768, 384);
      return;
    }

    // Soft base (NOT pitch-black so the canvas doesn't feel like a void).
    ctx.fillStyle = "#3A2818"
    ctx.fillRect(0, 0, w, h)

    // Compute tile offset based on camera (modulo tile size for repeat).
    const TILE = 64
    const camX = this.camera.x
    const camY = this.camera.y
    const offsetX = ((camX % TILE) + TILE) % TILE
    const offsetY = ((camY % TILE) + TILE) % TILE

    const startX = -offsetX - TILE
    const startY = -offsetY - TILE
    const endX = w + TILE
    const endY = h + TILE

    for (let y = startY; y < endY; y += TILE) {
      for (let x = startX; x < endX; x += TILE) {
        const wx = camX - w / 2 + x
        const wy = camY - h / 2 + y
        // Bright dirt palette with sin-based variation.
        const variance = Math.sin(wx * 0.013 + wy * 0.011) * 12
        const r = Math.floor(170 + variance)
        const g = Math.floor(128 + variance * 0.7)
        const b = Math.floor(88 + variance * 0.5)
        ctx.fillStyle = `rgb(${r}, ${g}, ${b})`
        ctx.fillRect(x, y, TILE, TILE)
        // Bottom + right edge shadow for subtle 3D depth.
        ctx.fillStyle = "rgba(0, 0, 0, 0.15)"
        ctx.fillRect(x, y + TILE - 4, TILE, 4)
        ctx.fillRect(x + TILE - 4, y, 4, TILE)
      }
    }

    // Grass tufts — Lineage-style wind-swept blades.
    // Drawn in two tones so they have highlights.
    for (let i = 0; i < 90; i++) {
      const seed = i * 9973
      const wx = camX - w / 2 + ((seed * 137) % (w + 200)) - 100
      const wy = camY - h / 2 + ((seed * 211) % (h + 200)) - 100
      const sx = wx - camX + w / 2
      const sy = wy - camY + h / 2
      if (sx < -10 || sx > w + 10 || sy < -10 || sy > h + 10) continue

      // Two blades per tuft, slightly different greens.
      const tone = (i % 3)
      const baseColor = tone === 0 ? "#5C8B3A" : tone === 1 ? "#6FA046" : "#4F7A2E"
      const tipColor = "#8FBE5C"

      // Back blade
      ctx.fillStyle = baseColor
      ctx.beginPath()
      ctx.moveTo(sx, sy + 6)
      ctx.lineTo(sx + 1, sy)
      ctx.lineTo(sx + 2, sy + 6)
      ctx.closePath()
      ctx.fill()

      // Front blade (slightly taller)
      ctx.fillStyle = baseColor
      ctx.beginPath()
      ctx.moveTo(sx + 4, sy + 5)
      ctx.lineTo(sx + 5, sy - 2)
      ctx.lineTo(sx + 6, sy + 5)
      ctx.closePath()
      ctx.fill()

      // Tiny highlight tip on the tallest blade
      ctx.fillStyle = tipColor
      ctx.fillRect(sx + 4, sy - 2, 1, 2)
    }

    // Pebbles / small stones
    ctx.fillStyle = "#9C9CAA"
    for (let i = 0; i < 30; i++) {
      const seed = i * 6151
      const wx = camX - w / 2 + ((seed * 197) % (w + 100)) - 50
      const wy = camY - h / 2 + ((seed * 313) % (h + 100)) - 50
      const sx = wx - camX + w / 2
      const sy = wy - camY + h / 2
      if (sx < -5 || sx > w + 5 || sy < -5 || sy > h + 5) continue

      // Small oval stone with subtle highlight.
      ctx.fillStyle = "#9C9CAA"
      ctx.beginPath()
      ctx.ellipse(sx, sy, 4, 3, 0, 0, Math.PI * 2)
      ctx.fill()
      ctx.fillStyle = "rgba(255, 255, 255, 0.25)"
      ctx.fillRect(sx - 2, sy - 1, 2, 1)
    }
  },

  drawGrid(ctx) {
    ctx.strokeStyle = "rgba(255, 255, 255, 0.04)"
    ctx.lineWidth = 1
    const TILE = 32
    const camX = this.camera.x
    const camY = this.camera.y
    const startX = Math.floor((camX - this.viewWidth / 2) / TILE) * TILE
    const startY = Math.floor((camY - this.viewHeight / 2) / TILE) * TILE
    const endX = startX + this.viewWidth + TILE
    const endY = startY + this.viewHeight + TILE

    for (let wx = startX; wx <= endX; wx += TILE) {
      const sx = wx - camX + this.viewWidth / 2
      ctx.beginPath()
      ctx.moveTo(sx, 0)
      ctx.lineTo(sx, this.viewHeight)
      ctx.stroke()
    }
    for (let wy = startY; wy <= endY; wy += TILE) {
      const sy = wy - camY + this.viewHeight / 2
      ctx.beginPath()
      ctx.moveTo(0, sy)
      ctx.lineTo(this.viewWidth, sy)
      ctx.stroke()
    }
  },

  drawEntity(ctx, e) {
    const [sx, sy] = this.toScreen(e.x, e.y)

    // Off-screen culling.
    if (sx < -50 || sx > this.viewWidth + 50 || sy < -50 || sy > this.viewHeight + 50) {
      return
    }

    const isSelf = e.color === "#22c55e"
    const isNPC = e.color === "#f97316"
    const isHovered = this.hoveredId === e.id
    const r = 14

    if (isSelf) {
      // Bright selection ring for the player.
      ctx.strokeStyle = "rgba(34, 197, 94, 0.55)"
      ctx.lineWidth = 3
      ctx.beginPath()
      ctx.arc(sx, sy, r + 7, 0, Math.PI * 2)
      ctx.stroke()
    }

    if (isHovered) {
      // Dashed cyan ring on the hovered entity so it's clearly
      // distinguishable from the always-on self ring.
      ctx.strokeStyle = "rgba(34, 211, 238, 0.95)"
      ctx.lineWidth = 2.5
      ctx.setLineDash([4, 3])
      ctx.beginPath()
      ctx.arc(sx, sy, r + 5, 0, Math.PI * 2)
      ctx.stroke()
      ctx.setLineDash([])
    }

    // Drop shadow on the ground.
    ctx.fillStyle = "rgba(0, 0, 0, 0.55)"
    ctx.beginPath()
    ctx.ellipse(sx, sy + r + 2, r * 1.1, r * 0.35, 0, 0, Math.PI * 2)
    ctx.fill()

    // Body (radial gradient for depth).
    const grad = ctx.createRadialGradient(sx - 4, sy - 4, 2, sx, sy, r)
    grad.addColorStop(0, this.lightenColor(e.color || "#9333ea", 0.3))
    grad.addColorStop(1, e.color || "#9333ea")
    ctx.fillStyle = grad
    ctx.beginPath()
    ctx.arc(sx, sy, r, 0, Math.PI * 2)
    ctx.fill()

    // Strong dark outline.
    ctx.strokeStyle = isSelf ? "#14532d" : (isNPC ? "#7C2D12" : "#1F2937")
    ctx.lineWidth = 2.5
    ctx.stroke()

    // Inner highlight ring for that classic "shiny sphere" feel.
    ctx.strokeStyle = "rgba(255, 255, 255, 0.25)"
    ctx.lineWidth = 1.2
    ctx.beginPath()
    ctx.arc(sx, sy, r - 3, 0, Math.PI * 2)
    ctx.stroke()

    // Skip the name label on the local player (selected-ring already
    // identifies them) — but always show names for NPCs and other PCs.
    if (e.name && !isSelf) {
      ctx.font = "11px serif"
      const tw = ctx.measureText(e.name).width
      const px = sx - tw / 2 - 6
      const py = sy - r - 18
      ctx.fillStyle = "rgba(0, 0, 0, 0.65)"
      ctx.fillRect(px, py, tw + 12, 16)
      ctx.strokeStyle = "rgba(255, 215, 0, 0.5)"
      ctx.lineWidth = 1
      ctx.strokeRect(px + 0.5, py + 0.5, tw + 11, 15)
      ctx.fillStyle = "#FFF"
      ctx.textAlign = "center"
      ctx.textBaseline = "middle"
      ctx.fillText(e.name, sx, py + 9)
      ctx.textAlign = "start"
      ctx.textBaseline = "alphabetic"
    }

    if (e.hp !== undefined && e.hp < (e.max_hp || 100)) {
      const hp = e.hp
      const max = e.max_hp || 100
      const pct = Math.max(0, hp / max)
      const bw = 32
      const bx = sx - bw / 2
      const by = sy + r + 4
      ctx.fillStyle = "rgba(0, 0, 0, 0.7)"
      ctx.fillRect(bx - 1, by - 1, bw + 2, 5)
      ctx.fillStyle = "#1A1A1A"
      ctx.fillRect(bx, by, bw, 3)
      ctx.fillStyle = pct > 0.5 ? "#22c55e" : pct > 0.25 ? "#FBBF24" : "#EF4444"
      ctx.fillRect(bx, by, bw * pct, 3)
    }
  },

  // Convert a hex color (#RRGGBB) to a lighter shade by `amount` (0..1).
  lightenColor(hex, amount) {
    const m = hex.match(/^#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i)
    if (!m) return hex
    const r = parseInt(m[1], 16)
    const g = parseInt(m[2], 16)
    const b = parseInt(m[3], 16)
    const lr = Math.min(255, Math.floor(r + (255 - r) * amount))
    const lg = Math.min(255, Math.floor(g + (255 - g) * amount))
    const lb = Math.min(255, Math.floor(b + (255 - b) * amount))
    return `rgb(${lr}, ${lg}, ${lb})`
  }
}