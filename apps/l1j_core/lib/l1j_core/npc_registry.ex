defmodule L1jCore.NPCRegistry do
  @moduledoc """
  Lightweight `Registry`-based name table for NPC processes.

  Distinct from `L1jCore.World.Registry` (which is the entity lookup
  used by the rest of the system) — this is a pure name table so
  NPCs can `Process.whereis/1` via `{:via, Registry, …}` and we
  can list / discover all live NPCs without scanning state.
  """

  def child_spec(_opts) do
    %{
      id: __MODULE__,
      start:
        {Registry, :start_link,
         [[keys: :unique, name: __MODULE__, partitions: System.schedulers_online()]]},
      type: :worker,
      restart: :permanent
    }
  end
end
