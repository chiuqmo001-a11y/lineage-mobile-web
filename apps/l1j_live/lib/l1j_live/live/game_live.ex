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
  alias L1jCore.Inventory
  alias L1jCore.Items

  @impl true
  def mount(_params, _session, socket) do
    id = new_character_id()
    {:ok, _} = ensure_character(id)

    if connected?(socket), do: subscribe_topics(socket)
    char = L1jCore.Character.get(id)

    {:ok,
     assign(socket,
       character_id: id,
       entities: entity_from_char(char),
       self_id: id,
       tick: 0,
       hp: char_hp(char),
       max_hp: char_max_hp(char),
       level: char_level(char)
     )}
  end

  defp new_character_id, do: "pc_" <> Integer.to_string(:rand.uniform(10_000))

  defp ensure_character(id) do
    case L1jCore.Character.start_link(id: id, x: 512, y: 384, name: "you") do
      {:ok, _pid} -> {:ok, :ok}
      {:error, {:already_started, _pid}} -> {:ok, :ok}
    end
  end

  defp subscribe_topics(socket) do
    PubSub.subscribe(L1j.PubSub, "world:tick")
    PubSub.subscribe(L1j.PubSub, "world:moves")
    PubSub.subscribe(L1j.PubSub, "world:npc_moves")
    PubSub.subscribe(L1j.PubSub, "world:pc_moves")
    PubSub.subscribe(L1j.PubSub, "world:pc_damage")
    PubSub.subscribe(L1j.PubSub, "world:npc_damage")
    socket
  end

  defp entity_from_char(nil), do: %{}

  defp entity_from_char(char) do
    %{
      char.id => %{
        id: char.id,
        name: char.name,
        x: char.x,
        y: char.y,
        color: "#22c55e",
        hp: char.hp
      }
    }
  end

  defp char_hp(nil), do: 100
  defp char_hp(char), do: char.hp

  defp char_max_hp(nil), do: 100
  defp char_max_hp(char), do: char.max_hp

  defp char_level(nil), do: 1
  defp char_level(char), do: char.level

  defp character_inventory(id) do
    case L1jCore.Character.get(id) do
      nil -> []
      char -> char.inventory
    end
  end

  @impl true
  def handle_event("move", %{"dx" => dx, "dy" => dy}, socket) do
    id = socket.assigns.character_id
    L1jCore.Character.move(id, dx, dy)
    {:noreply, socket}
  end

  @impl true
  def handle_event("attack", %{"target_id" => tid}, socket) do
    L1jCore.Character.set_target(socket.assigns.character_id, tid)
    {:noreply, socket}
  end

  def handle_event("equip_item", %{"item_id" => item_id, "slot" => slot}, socket) do
    with {:ok, item} <- Items.get(item_id),
         true <- slot in Inventory.slot_names(),
         slot_atom <- String.to_existing_atom(slot),
         {:ok, _} <-
           L1jCore.Character.equip(socket.assigns.character_id, %{item | slot: slot_atom}) do
      char = L1jCore.Character.get(socket.assigns.character_id)
      {:noreply, assign(socket, inventory: char.inventory, hp: char.hp, max_hp: char.max_hp)}
    else
      _ -> {:noreply, socket}
    end
  end

  def handle_event("unequip_slot", %{"slot" => slot}, socket) do
    if slot in Inventory.slot_names() do
      {:ok, _} =
        L1jCore.Character.unequip(socket.assigns.character_id, String.to_existing_atom(slot))

      char = L1jCore.Character.get(socket.assigns.character_id)
      {:noreply, assign(socket, inventory: char.inventory)}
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

  def handle_info({:pc_moved, id, x, y}, socket) do
    entities = socket.assigns.entities

    entities =
      Map.put(entities, id, %{
        id: id,
        name: id,
        x: x,
        y: y,
        color: "#22c55e"
      })

    {:noreply, push_event(socket, "entities", %{entities: entities})}
  end

  def handle_info({:pc_damaged, id, hp}, socket) do
    if id == socket.assigns.character_id do
      {:noreply, assign(socket, hp: hp)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:npc_damaged, id, hp}, socket) do
    entities = socket.assigns.entities
    me = Map.get(entities, id)

    entities =
      if me do
        Map.put(entities, id, %{me | hp: hp})
      else
        entities
      end

    {:noreply, push_event(socket, "entities", %{entities: entities})}
  end

  def handle_info({:world_tick, _}, socket) do
    {:noreply, push_event(socket, "tick", %{now: System.system_time(:millisecond)})}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    grid_w = 1024
    grid_h = 768
    hp_pct = (assigns.hp || 0) * 100 / (assigns.max_hp || 1)

    assigns =
      assign(assigns,
        grid_w: grid_w,
        grid_h: grid_h,
        hp_pct: hp_pct
      )

    ~H"""
    <div id="game-root" class="min-h-screen bg-slate-950 text-slate-100 flex flex-col">
      <header class="bg-slate-900 border-b border-slate-800 px-6 py-3 flex items-center justify-between">
        <h1 class="text-xl font-bold">🐉 l1j-web <span class="text-purple-400">/ live</span></h1>
        <div class="text-sm text-slate-400 flex items-center gap-4">
          <span>캐릭터 ID: <code class="text-slate-200">{@self_id}</code></span>
          <span class="px-2 py-0.5 bg-purple-700 text-purple-100 rounded text-xs font-semibold">Lv {@level}</span>
          <div class="flex items-center gap-2">
            <div class="w-32 bg-slate-800 rounded h-3 overflow-hidden">
              <div class="bg-red-500 h-full transition-all" style={"width: #{@hp_pct}%"}></div>
            </div>
            <span class="text-xs tabular-nums">{@hp}/{@max_hp}</span>
          </div>
          <span>· 20 Hz tick · WASD / 화살표로 이동</span>
        </div>
      </header>

      <main class="flex-1 flex items-start justify-center p-4 gap-4">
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

        <.live_component
          module={L1jLive.InventoryComponent}
          id="inv"
          character_id={@self_id}
          inventory={character_inventory(@self_id)}
        />
      </main>

      <footer class="bg-slate-900 border-t border-slate-800 px-6 py-2 text-xs text-slate-500">
        Phoenix LiveView 1.0 · BEAM VM · AOI Grid (1-zone demo)
      </footer>
    </div>
    """
  end
end
