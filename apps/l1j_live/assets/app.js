// LiveView entry — `assets/app.js`
import "phoenix_html"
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
window.liveSocket = liveSocket