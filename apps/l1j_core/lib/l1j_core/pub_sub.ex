defmodule L1jCore.PubSub do
  @moduledoc """
  PubSub instance name shared by all apps.

  Use `Phoenix.PubSub` directly with this name; we re-export for
  convenience and to make it easy to swap the underlying instance.
  """

  def name, do: L1j.PubSub
end
