// GameCanvas hook — renders the AOI grid + nearby entities on a 2D canvas.
export default {
  mounted() {
    this.canvas = this.el
    this.ctx = this.canvas.getContext("2d")
    this.entities = {}
    this.viewWidth = this.canvas.width
    this.viewHeight = this.canvas.height

    this.handleEvent("entities", ({entities}) => {
      this.entities = entities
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

  render() {
    const ctx = this.ctx
    if (!ctx) return

    // Background
    ctx.fillStyle = "#0a0a14"
    ctx.fillRect(0, 0, this.viewWidth, this.viewHeight)

    // Grid
    ctx.strokeStyle = "rgba(255,255,255,0.05)"
    ctx.lineWidth = 1
    for (let x = 0; x <= this.viewWidth; x += 32) {
      ctx.beginPath()
      ctx.moveTo(x, 0)
      ctx.lineTo(x, this.viewHeight)
      ctx.stroke()
    }
    for (let y = 0; y <= this.viewHeight; y += 32) {
      ctx.beginPath()
      ctx.moveTo(0, y)
      ctx.lineTo(this.viewWidth, y)
      ctx.stroke()
    }

    // Entities
    for (const id in this.entities) {
      const e = this.entities[id]
      ctx.fillStyle = e.color || "#9333ea"
      ctx.beginPath()
      ctx.arc(e.x, e.y, 12, 0, Math.PI * 2)
      ctx.fill()

      ctx.fillStyle = "#fff"
      ctx.font = "12px sans-serif"
      ctx.textAlign = "center"
      ctx.fillText(e.name || id, e.x, e.y - 18)
    }
  }
}
