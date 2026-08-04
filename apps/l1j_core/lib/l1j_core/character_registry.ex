defmodule L1jCore.CharacterRegistry do
  @moduledoc """
  Elixir `Registry` for player characters. Used by `Character`'s
  `:via` lookup and by GameLive for direct snapshots.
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
