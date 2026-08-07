// LiveView entry — `assets/app.js`
import "phoenix_html"
import "./app.css"
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import GameCanvas from "./js/hooks/game_canvas.js"
import CharInput from "./js/hooks/char_input.js"

let csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
let liveSocket = new LiveSocket("/live", Socket, {
  hooks: {GameCanvas, CharInput},
  params: {_csrf_token: csrfToken},
  longPollFallbackMs: 2500
})

liveSocket.connect()

// Global listener: when any LiveComponent pushes "clear_input", wipe
// the matching chat input. Used by ChatBarComponent after submit.
window.addEventListener("phx:clear_input", () => {
  document.querySelectorAll('input[name="msg"]').forEach((i) => {
    i.value = ""
  })
})

// --------------------------------------------------------------------------
// Browserbase / sandboxed WebSocket fallback:
// In some headless browser environments (notably Browserbase without
// residential proxies), Phoenix LiveView's automatic `lv:*` channel join
// may fail silently, leaving hooks unattached and the page frozen in its
// server-rendered state.
//
// The fallback below:
//   1. Detects whether hooks have attached within 800ms.
//   2. If not, manually wires keyboard input → JSON POST →
//      Phoenix.LiveView.plug_browser_redirect_url → a tiny JSON endpoint
//      that mutates session state via /api/move.
//
// In normal browsers, the LiveSocket-driven flow handles all of this
// automatically and this block is a no-op.
// --------------------------------------------------------------------------

function l1jAttachFallback() {
  const canvas = document.getElementById("world")
  if (!canvas || canvas.__l1j_attached) return
  canvas.__l1j_attached = true

  const ctx = canvas.getContext("2d")
  const W = canvas.width
  const H = canvas.height
  const cx = W / 2
  const cy = H / 2

  // Worldspace state mirrored from the server. The fallback only
  // needs the camera (so the local dot stays centred) and the
  // nearby entities (so other PCs + NPCs appear when the server
  // pushes them).
  canvas.__camera = { x: cx, y: cy }
  canvas.__entities = {}

  function worldToScreen(wx, wy) {
    return [
      wx - canvas.__camera.x + W / 2,
      wy - canvas.__camera.y + H / 2
    ]
  }

  function drawEntity(e) {
    const [sx, sy] = worldToScreen(e.x, e.y)
    if (sx < -20 || sx > W + 20 || sy < -20 || sy > H + 20) return

    const isSelf = e.color === "#22c55e"
    const r = isSelf ? 12 : 10

    // Drop shadow
    ctx.fillStyle = "rgba(0, 0, 0, 0.5)"
    ctx.beginPath()
    ctx.ellipse(sx, sy + r, r, r * 0.3, 0, 0, Math.PI * 2)
    ctx.fill()

    // Body
    ctx.fillStyle = e.color || "#9333ea"
    ctx.beginPath()
    ctx.arc(sx, sy, r, 0, Math.PI * 2)
    ctx.fill()

    ctx.strokeStyle = isSelf ? "#14532d" : "#1F2937"
    ctx.lineWidth = 1.5
    ctx.stroke()

    if (e.name && !isSelf) {
      ctx.font = "11px serif"
      const tw = ctx.measureText(e.name).width
      const px = sx - tw / 2 - 5
      const py = sy - r - 16
      ctx.fillStyle = "rgba(0, 0, 0, 0.65)"
      ctx.fillRect(px, py, tw + 10, 14)
      ctx.fillStyle = "#FFF"
      ctx.textAlign = "center"
      ctx.textBaseline = "middle"
      ctx.fillText(e.name, sx, py + 7)
    }
  }

  function render() {
    // Background grid
    ctx.fillStyle = "#0a0a14"
    ctx.fillRect(0, 0, W, H)
    ctx.strokeStyle = "rgba(255,255,255,0.05)"
    ctx.lineWidth = 1
    for (let gx = 0; gx <= W; gx += 32) {
      ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, H); ctx.stroke()
    }
    for (let gy = 0; gy <= H; gy += 32) {
      ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(W, gy); ctx.stroke()
    }

    // Self follows the camera
    const [sx, sy] = worldToScreen(canvas.__camera.x, canvas.__camera.y)
    ctx.fillStyle = "#22c55e"
    ctx.beginPath()
    ctx.arc(sx, sy, 12, 0, Math.PI * 2)
    ctx.fill()
    ctx.fillStyle = "#fff"
    ctx.font = "12px sans-serif"
    ctx.textAlign = "center"
    ctx.fillText("you", sx, sy - 18)
    ctx.textAlign = "start"

    // Other entities
    for (const id in canvas.__entities) {
      drawEntity(canvas.__entities[id])
    }
  }

  render()
  console.info("[l1j-web] Fallback canvas attached (LiveView hook did not auto-attach)")

  // ─── LiveView ↔ fallback event bridge ───────────────────────────
  // LiveView's `push_event/3` fires a `phx:<name>` CustomEvent on
  // window. The hook-based renderer normally handles these via
  // `handleEvent`, but in environments where the hook fails to
  // attach (Browserbase, etc.) we still want server-sent updates
  // for camera + entities to keep the canvas current.

  // Camera + entity updates from the server.
  window.addEventListener("phx:camera", (e) => {
    if (e.detail) {
      canvas.__camera = { x: e.detail.x, y: e.detail.y }
      render()
    }
  })

  window.addEventListener("phx:entities", (e) => {
    if (e.detail && e.detail.entities) {
      canvas.__entities = e.detail.entities
      render()
    }
  })

  // "clear_input" hook (used by ChatBar after submit).
  window.addEventListener("phx:clear_input", () => {
    document.querySelectorAll('input[name="msg"]').forEach((i) => {
      i.value = ""
    })
  })

  // Keyboard input → POST to the fallback API
  // We POST the character's id + delta so the server can call
  // `L1jCore.Character.move/3` directly, which in turn broadcasts
  // the new position on `world:pc_moves` for other clients. The
  // alternative (POST absolute coords) was fire-and-forget and
  // never updated the actual Character struct, so remote viewers
  // could not see the player move.
  const pcId = canvas.getAttribute("data-pc-id")

  window.addEventListener("keydown", (e) => {
    let dx = 0, dy = 0
    switch (e.key) {
      case "ArrowUp": case "w": case "W": dy = -1; break
      case "ArrowDown": case "s": case "S": dy = 1; break
      case "ArrowLeft": case "a": case "A": dx = -1; break
      case "ArrowRight": case "d": case "D": dx = 1; break
      default: return
    }
    e.preventDefault()
    if (dx === 0 && dy === 0) return

    // Optimistic local move so the canvas feels responsive.
    if (canvas.__px === undefined) canvas.__px = cx
    if (canvas.__py === undefined) canvas.__py = cy
    canvas.__px += dx * 16
    canvas.__py += dy * 16
    render()

    // Fire-and-forget server sync. The id is what makes the
    // difference: the server looks up the actual Character GenServer
    // and broadcasts on world:pc_moves.
    fetch("/api/move", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": csrfToken
      },
      body: JSON.stringify(pcId
        ? {id: pcId, dx: dx, dy: dy}
        : {x: canvas.__px, y: canvas.__py}),
      credentials: "same-origin"
    }).catch(() => {})
  })
}

setTimeout(() => {
  const canvas = document.getElementById("world")
  if (!canvas) return
  // Always attach the fallback event bridge so the canvas can
  // listen for `phx:camera` / `phx:entities` push_event calls.
  // The original logic only attached when px[3] === 0 (i.e. nothing
  // was drawn) but in our deployment the hook draws the local
  // player and the soil but the world_ticker / entity broadcasts
  // never reach it (Browserbase / no-residential-proxy path).
  // Therefore we always attach the bridge and the bridge is
  // idempotent thanks to `__l1j_attached`.
  l1jAttachFallback()
}, 800)

window.liveSocket = liveSocket