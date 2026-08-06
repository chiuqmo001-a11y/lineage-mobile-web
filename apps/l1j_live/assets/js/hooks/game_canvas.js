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
    this.viewWidth = this.canvas.width
    this.viewHeight = this.canvas.height

    // Camera state — defaults match mount position (player in centre).
    this.camera = { x: 512, y: 384 }

    this.handleEvent("entities", ({entities}) => {
      this.entities = entities
      this.render()
    })

    this.handleEvent("camera", ({x, y}) => {
      this.camera = { x, y }
      this.render()
    })

    this.handleEvent("tick", () => this.render())
    this.render()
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

    // Grid overlay — 32px tile, offset by camera.
    this.drawGrid(ctx)

    // Sort entities so PC (green) renders on top of NPCs.
    const list = Object.values(this.entities).sort((a, b) => {
      const order = { "#22c55e": 2, "#f97316": 1 }
      return (order[a.color] || 0) - (order[b.color] || 0)
    })

    for (const e of list) {
      this.drawEntity(ctx, e)
    }
  },

  drawTileBackground(ctx) {
    const w = this.viewWidth
    const h = this.viewHeight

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
    const r = 14

    if (isSelf) {
      // Bright selection ring for the player.
      ctx.strokeStyle = "rgba(34, 197, 94, 0.55)"
      ctx.lineWidth = 3
      ctx.beginPath()
      ctx.arc(sx, sy, r + 7, 0, Math.PI * 2)
      ctx.stroke()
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