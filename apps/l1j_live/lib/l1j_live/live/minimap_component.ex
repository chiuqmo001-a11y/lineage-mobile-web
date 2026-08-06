defmodule L1jLive.MinimapComponent do
  @moduledoc """
  Top-right minimap.

  Shows the world as a 128×128 minimap. The green dot is the player.
  The gold rectangle shows the camera's current viewport (so you
  always know which slice of the world is visible in the main canvas).
  """

  use L1jLive, :live_component

  attr(:character, :map, required: true)
  attr(:id, :string, default: "minimap")

  @world_w 4096
  @world_h 4096
  @viewport_w 1024
  @viewport_h 768
  @mm_size 128

  @impl true
  def render(assigns) do
    # Player position in world space → minimap pixel space.
    px = clamp_norm(assigns.character.x / @world_w) * @mm_size
    py = clamp_norm(assigns.character.y / @world_h) * @mm_size

    # Camera viewport rect (top-left, width, height) in minimap coords.
    cx = assigns.character.x
    cy = assigns.character.y

    rect_x = clamp_norm((cx - @viewport_w / 2) / @world_w) * @mm_size
    rect_y = clamp_norm((cy - @viewport_h / 2) / @world_h) * @mm_size
    rect_w = @viewport_w / @world_w * @mm_size
    rect_h = @viewport_h / @world_h * @mm_size

    assigns =
      assign(assigns,
        px: px,
        py: py,
        rect_x: rect_x,
        rect_y: rect_y,
        rect_w: rect_w,
        rect_h: rect_h
      )

    ~H"""
    <div class="relative w-32 h-32" title="World map">
      <div class="minimap-frame absolute inset-0"></div>

      <svg viewBox="0 0 128 128" class="absolute inset-0 w-full h-full pointer-events-none">
        <rect
          x={@rect_x}
          y={@rect_y}
          width={@rect_w}
          height={@rect_h}
          fill="none"
          stroke="#DAA520"
          stroke-width="1"
          opacity="0.6"
        />
        <circle cx={@px} cy={@py} r="3" fill="#22c55e" stroke="#FFF" stroke-width="1"/>
        <circle cx={@px} cy={@py} r="6" fill="none" stroke="#22c55e" stroke-width="0.5" opacity="0.5"/>
      </svg>
    </div>
    """
  end

  defp clamp_norm(v) when is_number(v) and v < 0, do: 0
  defp clamp_norm(v) when is_number(v) and v > 1, do: 1
  defp clamp_norm(v) when is_number(v), do: v
  defp clamp_norm(_), do: 0.5
end
