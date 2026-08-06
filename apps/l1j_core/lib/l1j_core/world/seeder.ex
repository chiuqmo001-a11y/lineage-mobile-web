defmodule L1jCore.World.Seeder do
  @moduledoc """
  Spawns a fixed roster of NPCs at application start so the demo
  always has something to interact with.

  Each NPC lives near the spawn point (512, 384). Real games would
  load these from a template table.
  """

  alias L1jCore.NPC

  @roster [
    %{id: "slime_1", name: "Green Slime", x: 400.0, y: 384.0, hp: 30},
    %{id: "slime_2", name: "Red Slime", x: 624.0, y: 384.0, hp: 35},
    %{id: "goblin_1", name: "Goblin", x: 512.0, y: 280.0, hp: 60},
    %{id: "wolf_1", name: "Wolf", x: 460.0, y: 480.0, hp: 70},
    %{id: "orc_1", name: "Orc Warrior", x: 600.0, y: 470.0, hp: 120}
  ]

  @doc "Spawn the demo NPC roster. Idempotent — already-started NPCs are skipped."
  def seed! do
    for npc <- @roster do
      args =
        for {k, v} <- npc, do: {k, v}

      case NPC.start_link(args) do
        {:ok, _pid} -> :ok
        {:error, {:already_started, _pid}} -> :ok
      end
    end

    :ok
  end

  @doc "Number of NPCs in the roster (for tests)."
  def roster_size, do: length(@roster)

  @doc "Return the roster for inspection (tests / docs)."
  def roster, do: @roster
end
