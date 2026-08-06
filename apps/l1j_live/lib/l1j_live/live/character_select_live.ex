defmodule L1jLive.CharacterSelectLive do
  @moduledoc """
  Lightweight character selection screen.

  For now we render one synthetic character per account (the
  in-memory `L1jCore.Character`) and an "Enter World" button that
  navigates to `/game`. When Postgres is wired in, this LiveView
  will list real `L1jPersistence.Characters.Character` records
  for the logged-in user.
  """

  use L1jLive, :live_view
  alias L1jCore.Character

  @impl true
  def mount(_params, _session, socket) do
    # For now: just spin up a Character GenServer if one isn't running.
    id = "pc_" <> Integer.to_string(:rand.uniform(10_000))

    case Character.start_link(id: id, x: 512, y: 384, name: "Hero") do
      {:ok, _} -> :ok
      {:error, {:already_started, _}} -> :ok
    end

    {:ok,
     assign(socket,
       characters: [
         %{
           id: id,
           name: "Hero",
           level: 1,
           zone: "starting"
         }
       ],
       selected: id
     )}
  end

  @impl true
  def handle_event("select", %{"id" => id}, socket) do
    {:noreply, assign(socket, selected: id)}
  end

  def handle_event("enter", _params, socket) do
    {:noreply, push_navigate(socket, to: ~p"/game")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-slate-950 text-slate-100 flex flex-col items-center justify-center p-8">
      <h1 class="text-3xl font-bold mb-6">캐릭터 선택</h1>

      <div class="w-full max-w-2xl space-y-3">
        <%= for char <- @characters do %>
          <button
            type="button"
            phx-click="select"
            phx-value-id={char.id}
            class={"w-full text-left px-6 py-4 rounded-lg border transition " <>
              if @selected == char.id,
                do: "border-purple-500 bg-purple-900/30",
                else: "border-slate-700 bg-slate-900 hover:border-slate-500"}
          >
            <div class="flex items-center justify-between">
              <div>
                <div class="text-lg font-bold">{char.name}</div>
                <div class="text-sm text-slate-400">{char.zone}</div>
              </div>
              <div class="text-sm text-purple-300">Lv {char.level}</div>
            </div>
          </button>
        <% end %>
      </div>

      <button
        type="button"
        phx-click="enter"
        class="mt-8 px-8 py-3 bg-purple-600 hover:bg-purple-500 rounded font-semibold transition"
      >
        월드 입장 →
      </button>
    </div>
    """
  end
end
