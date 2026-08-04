// CharInput hook — keyboard arrow keys + WASD to push move events.
export default {
  mounted() {
    this.handler = (e) => {
      let dx = 0, dy = 0
      switch (e.key) {
        case "ArrowUp": case "w": case "W": dy = -1; break
        case "ArrowDown": case "s": case "S": dy = 1; break
        case "ArrowLeft": case "a": case "A": dx = -1; break
        case "ArrowRight": case "d": case "D": dx = 1; break
        default: return
      }
      e.preventDefault()
      this.pushEvent("move", {dx, dy})
    }
    window.addEventListener("keydown", this.handler)
  },
  destroyed() {
    window.removeEventListener("keydown", this.handler)
  }
}
