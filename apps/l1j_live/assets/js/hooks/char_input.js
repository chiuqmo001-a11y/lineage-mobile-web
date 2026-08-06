// CharInput hook — keyboard arrow keys + WASD to push move events.
//
// Only fires when the user is NOT typing into an input/textarea/contenteditable.
// Otherwise chat-bar input, login forms, etc. would receive character
// movement for every arrow/WASD key press, swallowing the user's input.
export default {
  mounted() {
    this.handler = (e) => {
      const active = document.activeElement

      if (
        active &&
        (active.tagName === "INPUT" ||
          active.tagName === "TEXTAREA" ||
          active.isContentEditable)
      ) {
        // Let the input field consume the key normally.
        return
      }

      let dx = 0,
        dy = 0

      switch (e.key) {
        case "ArrowUp":
        case "w":
        case "W":
          dy = -1
          break
        case "ArrowDown":
        case "s":
        case "S":
          dy = 1
          break
        case "ArrowLeft":
        case "a":
        case "A":
          dx = -1
          break
        case "ArrowRight":
        case "d":
        case "D":
          dx = 1
          break
        default:
          return
      }

      e.preventDefault()
      this.pushEvent("move", { dx, dy })
    }
    window.addEventListener("keydown", this.handler)
  },
  destroyed() {
    window.removeEventListener("keydown", this.handler)
  }
}
