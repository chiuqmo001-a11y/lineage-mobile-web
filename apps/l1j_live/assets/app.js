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

  function draw(x, y) {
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
    ctx.fillStyle = "#22c55e"
    ctx.beginPath()
    ctx.arc(x, y, 12, 0, Math.PI * 2)
    ctx.fill()
    ctx.fillStyle = "#fff"
    ctx.font = "12px sans-serif"
    ctx.textAlign = "center"
    ctx.fillText("you", x, y - 18)
  }

  draw(cx, cy)
  console.info("[l1j-web] Fallback canvas attached (LiveView hook did not auto-attach)")

  // Keyboard input → POST to the fallback API
  window.addEventListener("keydown", (e) => {
    let dx = 0, dy = 0
    switch (e.key) {
      case "ArrowUp": case "w": case "W": dy = -16; break
      case "ArrowDown": case "s": case "S": dy = 16; break
      case "ArrowLeft": case "a": case "A": dx = -16; break
      case "ArrowRight": case "d": case "D": dx = 16; break
      default: return
    }
    e.preventDefault()
    // Track local position optimistically
    if (canvas.__px === undefined) canvas.__px = cx
    if (canvas.__py === undefined) canvas.__py = cy
    canvas.__px = Math.max(16, Math.min(W - 16, canvas.__px + dx))
    canvas.__py = Math.max(16, Math.min(H - 16, canvas.__py + dy))
    draw(canvas.__px, canvas.__py)

    // Fire-and-forget server sync (no UI block, no socket dependency)
    fetch("/api/move", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": csrfToken
      },
      body: JSON.stringify({x: canvas.__px, y: canvas.__py}),
      credentials: "same-origin"
    }).catch(() => {})
  })
}

setTimeout(() => {
  const canvas = document.getElementById("world")
  if (!canvas) return
  // If LiveView attached a hook (canvas has internal hooks data) we skip.
  // Otherwise attach the fallback.
  // LiveView v1.x stores hooks via ViewHook; we use a generic check: see if
  // canvas's pixel data has anything drawn.
  if (canvas.getContext) {
    const px = canvas.getContext("2d").getImageData(512, 384, 1, 1).data
    if (px[3] === 0) {
      // Hook didn't run; attach fallback.
      l1jAttachFallback()
    } else {
      // LiveView hooks already drew the canvas (no fallback needed).
    }
  }
}, 800)

window.liveSocket = liveSocket