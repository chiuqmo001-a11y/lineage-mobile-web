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

    if connected?(socket) do
      PubSub.subscribe(L1j.PubSub, "world:tick")
      PubSub.subscribe(L1j.PubSub, "world:moves")
      PubSub.subscribe(L1j.PubSub, "world:npc_moves")
      PubSub.subscribe(L1j.PubSub, "world:pc_moves")
      PubSub.subscribe(L1j.PubSub, "world:pc_damage")
      PubSub.subscribe(L1j.PubSub, "world:npc_damage")
      PubSub.subscribe(L1j.PubSub, "world:pc_joins")
    end

    char = L1jCore.Character.get(id)

    socket =
      socket
      |> assign(
        character_id: id,
        entities: entity_from_char(char),
        self_id: id,
        tick: 0,
        hp: char_hp(char),
        max_hp: char_max_hp(char),
        level: char_level(char)
      )

    # Push initial camera so the canvas hook centres on the
    # character's spawn position right away (not just after a move).
    if connected?(socket) and char do
      socket =
        push_event(socket, "camera", %{x: char.x, y: char.y, viewport_w: 1024, viewport_h: 768})

      {:ok, socket}
    else
      {:ok, socket}
    end
  end

  defp new_character_id, do: "pc_" <> Integer.to_string(:rand.uniform(10_000))

  defp ensure_character(id) do
    case L1jCore.Character.start_link(id: id, x: 512, y: 384, name: "you") do
      {:ok, _pid} -> {:ok, :ok}
      {:error, {:already_started, _pid}} -> {:ok, :ok}
    end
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

  # Push the player's current world position to the client so
  # the canvas hook can re-centre its camera.
  defp push_camera(socket, id) do
    case L1jCore.Character.get(id) do
      nil ->
        :ok

      char ->
        push_event(socket, "camera", %{
          x: char.x,
          y: char.y,
          viewport_w: 1024,
          viewport_h: 768
        })
    end
  end

  @impl true
  def handle_event("move", %{"dx" => dx, "dy" => dy}, socket) do
    id = socket.assigns.character_id
    L1jCore.Character.move(id, dx, dy)
    push_camera(socket, id)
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

    char =
      Map.merge(
        %{
          name: "you",
          level: 1,
          hp: assigns.hp || 100,
          max_hp: assigns.max_hp || 100,
          mp: 50,
          max_mp: 50,
          exp: 50,
          max_exp: 100,
          x: 512.0,
          y: 384.0
        },
        build_char_map(assigns)
      )

    assigns =
      assign(assigns,
        grid_w: grid_w,
        grid_h: grid_h,
        char: char
      )

    ~H"""
    <div id="game-root" class="min-h-screen text-slate-100 flex flex-col bg-game">
      <!-- Top bar: HUD with name + level orb + HP/MP/EXP bars -->
      <header class="px-4 py-2 border-b border-yellow-900/40" style="background: rgba(20, 15, 8, 0.85);">
        <div class="flex items-center justify-between gap-4">
          <.live_component
            module={L1jLive.HUDComponent}
            id="hud"
            character={@char}
          />

          <div class="flex items-center gap-3">
            <.live_component
              module={L1jLive.MinimapComponent}
              id="mm"
              character={@char}
            />

            <a
              href="/characters"
              class="text-[11px] gold-faded-text hover:gold-text px-2 py-1 gold-frame"
            >
              ← 캐릭터
            </a>
          </div>
        </div>
      </header>

      <!-- Main canvas area: tile background + JS-rendered entities -->
      <main class="flex-1 relative overflow-hidden bg-game">
        <div class="absolute inset-0 flex items-center justify-center">
          <div class="relative">
            <canvas
              id="world"
              phx-hook="GameCanvas"
              width={@grid_w}
              height={@grid_h}
              class="rounded shadow-2xl border-2 border-yellow-900/60"
            >
            </canvas>
            <div class="absolute top-2 left-2 npc-name-plate">
              tile 32×32 · entities {map_size(@entities)}
            </div>
          </div>
        </div>
      </main>

      <!-- Bottom HUD: status window + chat + hotkeys -->
      <footer class="px-4 py-2 flex items-end gap-3 border-t border-yellow-900/40" style="background: rgba(20, 15, 8, 0.85);">
        <.live_component
          module={L1jLive.StatusWindowComponent}
          id="status-window"
          character={@char}
        />

        <div class="flex-1 flex flex-col gap-1">
          <.live_component
            module={L1jLive.ChatBarComponent}
            id="chat-bar"
          />
        </div>

        <.live_component module={L1jLive.HotkeyBarComponent} id="hotkeys" />

        <.live_component
          module={L1jLive.InventoryComponent}
          id="inv"
          character_id={@self_id}
          inventory={character_inventory(@self_id)}
        />
      </footer>
    </div>
    """
  end

  defp build_char_map(assigns) do
    %{
      id: assigns.self_id,
      name: Map.get(assigns, :name, "you"),
      level: Map.get(assigns, :level, 1),
      hp: Map.get(assigns, :hp, 100),
      max_hp: Map.get(assigns, :max_hp, 100)
    }
  end
end
