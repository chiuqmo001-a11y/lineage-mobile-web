defmodule L1jLive.GameLive do
  @moduledoc """
  GameLive — main in-browser game screen.

  Subscribes to `world:tick` and renders nearby entities on the canvas.
  Currently a 1-zone demo where every connected player moves around
  a 1024x768 grid. Each `move` event updates in-memory state and
  broadcasts the change to all other viewers via PubSub.
  """

  use L1jLive, :live_view
  alias Phoenix.PubSub

  @grid_w 1024
  @grid_h 768

  @impl true
  def mount(_params, _session, socket) do
    id = "pc_" <> Integer.to_string(:rand.uniform(10_000))

    if connected?(socket) do
      PubSub.subscribe(L1j.PubSub, "world:tick")
      PubSub.subscribe(L1j.PubSub, "world:moves")
      PubSub.subscribe(L1j.PubSub, "world:npc_moves")
    end

    entities = %{
      id => %{id: id, name: "you", x: @grid_w / 2, y: @grid_h / 2, color: "#22c55e"}
    }

    {:ok,
     assign(socket,
       character_id: id,
       entities: entities,
       self_id: id,
       tick: 0
     )}
  end

  @impl true
  def handle_event("move", %{"dx" => dx, "dy" => dy}, socket) do
    id = socket.assigns.character_id
    entities = socket.assigns.entities
    me = Map.get(entities, id)

    if me do
      new_x = clamp(me.x + dx * 16, 16, @grid_w - 16)
      new_y = clamp(me.y + dy * 16, 16, @grid_h - 16)

      updated = Map.put(entities, id, %{me | x: new_x, y: new_y})
      PubSub.broadcast(L1j.PubSub, "world:moves", {:moved, id, new_x, new_y})

      {:noreply, push_event(socket, "entities", %{entities: updated})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:moved, id, x, y}, socket) do
    entities = socket.assigns.entities
    me = Map.get(entities, id, %{id: id, name: id, color: "#9333ea"})

    entities =
      Map.put(entities, id, %{me | x: x, y: y, name: id, color: "#9333ea"})

    {:noreply, push_event(socket, "entities", %{entities: entities})}
  end

  def handle_info({:npc_moved, id, x, y}, socket) do
    entities = socket.assigns.entities
    me = Map.get(entities, id, %{id: id, name: id, color: "#f97316"})

    entities =
      Map.put(entities, id, %{me | x: x, y: y, name: id, color: "#f97316"})

    {:noreply, push_event(socket, "entities", %{entities: entities})}
  end

  def handle_info({:world_tick, _}, socket) do
    {:noreply, push_event(socket, "tick", %{now: System.system_time(:millisecond)})}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  defp clamp(v, lo, hi), do: v |> max(lo) |> min(hi)

  @impl true
  def render(assigns) do
    grid_w = 1024
    grid_h = 768
    assigns = assign(assigns, grid_w: grid_w, grid_h: grid_h)

    ~H"""
    <div id="game-root" class="min-h-screen bg-slate-950 text-slate-100 flex flex-col">
      <header class="bg-slate-900 border-b border-slate-800 px-6 py-3 flex items-center justify-between">
        <h1 class="text-xl font-bold">🐉 l1j-web <span class="text-purple-400">/ live</span></h1>
        <div class="text-sm text-slate-400">
          캐릭터 ID: <code class="text-slate-200">{@self_id}</code>
          · 20 Hz tick · WASD / 화살표로 이동
        </div>
      </header>

      <main class="flex-1 flex items-center justify-center p-4">
        <div class="relative">
          <canvas
            id="world"
            phx-hook="GameCanvas"
            width={@grid_w}
            height={@grid_h}
            class="rounded-lg border border-slate-800 shadow-2xl bg-slate-900"
          >
          </canvas>
          <div class="absolute top-3 left-3 bg-slate-950/70 rounded px-3 py-2 text-xs text-slate-300">
            <div>tile: 32×32</div>
            <div>entities: {map_size(@entities)}</div>
          </div>
        </div>
      </main>

      <footer class="bg-slate-900 border-t border-slate-800 px-6 py-2 text-xs text-slate-500">
        Phoenix LiveView 1.0 · BEAM VM · AOI Grid (1-zone demo)
      </footer>
    </div>
    """
  end
end
