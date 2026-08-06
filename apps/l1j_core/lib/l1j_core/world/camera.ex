defmodule L1jCore.World.Camera do
  @moduledoc """
  Camera tracking state.

  The camera always centres on the `target_x/target_y` (typically the
  player's world-space coordinates). Anything drawn on the canvas
  converts world coords to screen coords via `world_to_screen/3`.

  World bounds (4096×4096 by default) clamp the target position so
  the camera doesn't pan off the edge of the map.
  """

  defstruct [
    :target_x,
    :target_y,
    :viewport_w,
    :viewport_h,
    :world_w,
    :world_h
  ]

  @type t :: %__MODULE__{
          target_x: float(),
          target_y: float(),
          viewport_w: pos_integer(),
          viewport_h: pos_integer(),
          world_w: pos_integer(),
          world_h: pos_integer()
        }

  @doc "Build a camera that frames the given target inside the viewport."
  def new(target_x, target_y, viewport_w, viewport_h, world_w \\ 4096, world_h \\ 4096) do
    %__MODULE__{
      target_x: clamp(target_x, viewport_w / 2, world_w - viewport_w / 2),
      target_y: clamp(target_y, viewport_h / 2, world_h - viewport_h / 2),
      viewport_w: viewport_w,
      viewport_h: viewport_h,
      world_w: world_w,
      world_h: world_h
    }
  end

  @doc "Re-centre the camera on a new target (clamped to world bounds)."
  def follow(%__MODULE__{} = cam, target_x, target_y) do
    %{
      cam
      | target_x: clamp(target_x, cam.viewport_w / 2, cam.world_w - cam.viewport_w / 2),
        target_y: clamp(target_y, cam.viewport_h / 2, cam.world_h - cam.viewport_h / 2)
    }
  end

  @doc "Convert a world coordinate to a screen coordinate."
  def world_to_screen(%__MODULE__{} = cam, wx, wy) do
    cx = cam.viewport_w / 2
    cy = cam.viewport_h / 2

    sx = wx - cam.target_x + cx
    sy = wy - cam.target_y + cy
    {sx, sy}
  end

  @doc "Convert a screen coordinate back to a world coordinate."
  def screen_to_world(%__MODULE__{} = cam, sx, sy) do
    cx = cam.viewport_w / 2
    cy = cam.viewport_h / 2

    wx = sx + cam.target_x - cx
    wy = sy + cam.target_y - cy
    {wx, wy}
  end

  @doc "Visible world rectangle (top-left, bottom-right corners)."
  def visible_rect(%__MODULE__{} = cam) do
    {wx1, wy1} = screen_to_world(cam, 0, 0)
    {wx2, wy2} = screen_to_world(cam, cam.viewport_w, cam.viewport_h)
    {wx1, wy1, wx2, wy2}
  end

  @doc "Whether the given world point is inside the viewport."
  def in_viewport?(%__MODULE__{} = cam, wx, wy) do
    {x1, y1, x2, y2} = visible_rect(cam)
    wx >= x1 and wx <= x2 and wy >= y1 and wy <= y2
  end

  defp clamp(v, lo, hi), do: v |> max(lo) |> min(hi)
end
