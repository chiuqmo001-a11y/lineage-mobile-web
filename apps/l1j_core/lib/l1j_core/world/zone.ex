defmodule L1jCore.World.Zone do
  @moduledoc """
  Zone descriptor — a rectangular region of the world with
  gameplay rules (safe/non-safe, PvP allowed, default
  respawn point, allowed races).

  A `Zone` is a *value*; it is referenced by ID from spawn
  tables and chat commands. The runtime data lives in
  `L1jCore.World.ZoneRegistry`.
  """

  @type id :: atom()

  @type t :: %__MODULE__{
          id: id(),
          name: String.t(),
          x: non_neg_integer(),
          y: non_neg_integer(),
          w: pos_integer(),
          h: pos_integer(),
          safe: boolean(),
          pvp: boolean(),
          min_level: non_neg_integer(),
          max_level: pos_integer() | :infinity,
          adjacent: [id()]
        }

  defstruct [
    :id,
    :name,
    :x,
    :y,
    :w,
    :h,
    safe: false,
    pvp: false,
    min_level: 1,
    max_level: 99,
    adjacent: []
  ]

  @doc "Centre of the zone — used as default respawn."
  def centre(%__MODULE__{x: x, y: y, w: w, h: h}) do
    {x + div(w, 2), y + div(h, 2)}
  end

  @doc "Whether the given world coord is inside the zone."
  def contains?(%__MODULE__{x: x, y: y, w: w, h: h}, wx, wy) do
    wx >= x and wx < x + w and wy >= y and wy < y + h
  end

  @doc "Whether the zone is safe (no PvP, no damage, no spawn)."
  def safe?(%__MODULE__{safe: safe}), do: safe

  @doc "Whether PvP is allowed."
  def pvp?(%__MODULE__{pvp: pvp}), do: pvp

  @doc "Whether a character of the given level is allowed in."
  def level_allowed?(%__MODULE__{} = zone, level) do
    level >= zone.min_level and
      (zone.max_level == :infinity or level <= zone.max_level)
  end
end
