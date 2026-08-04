defmodule L1jPersistence.Repo do
  @moduledoc """
  Ecto Repo for PostgreSQL.

  Currently a stub — Ecto will be added when the database is provisioned.
  All persistence flows use this module so swapping in Ecto is a one-line change.
  """

  @doc "Stub: returns {:ok, nil} for now. Replace with Ecto.Repo behavior later."
  def child_spec(_args) do
    %{
      id: __MODULE__,
      start: {Agent, :start_link, [fn -> :ok end, [name: __MODULE__]]},
      type: :worker
    }
  end
end
