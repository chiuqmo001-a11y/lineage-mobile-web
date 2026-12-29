defmodule L1jLive.GameLive do
  @moduledoc """
  GameLive — main in-browser game screen.

  Subscribes to `world:tick` and renders nearby entities on the canvas.
  Currently a 1-zone demo where every connected player moves around
  a 1024x768 grid. Each `move` event updates in-memory state and
  broadcasts the change to all other viewers via PubSub.
  """

  use L1jLive, :live_view
  @dev_routes Application.compile_env(:l1j_live, :dev_routes, false)
  alias Phoenix.PubSub
  alias L1jCore.Inventory
  alias L1jCore.Items
  alias L1jLive.EntitiesSync

  @impl true
  def mount(_params, session, socket) do
    # Reuse the session-stored character_id (cookie) when the same
    # browser reconnects so a F5 doesn't roll a new PC. The static
    # (disconnected) mount also runs once before the WebSocket mount,
    # so this branching keeps both passes in sync. The cookie itself
    # is managed by `L1jLive.Session.build/1` (router stage).
    id = session["character_id"] || new_character_id()

    # Spawn the character at the centre of town_center so the
    # camera frames the city on first mount. NPC rosters that
    # are anchored to other zones remain visible only after the
    # player moves; this keeps the first-frame demo intentional.
    spawn_xy = default_spawn_xy()
    {:ok, _} = ensure_character(id, spawn_xy)

    if connected?(socket) do
      PubSub.subscribe(L1j.PubSub, "world:tick")
      PubSub.subscribe(L1j.PubSub, "world:moves")
      PubSub.subscribe(L1j.PubSub, "world:npc_moves")
      PubSub.subscribe(L1j.PubSub, "world:pc_moves")
      PubSub.subscribe(L1j.PubSub, "world:pc_damage")
      PubSub.subscribe(L1j.PubSub, "world:npc_damage")
      PubSub.subscribe(L1j.PubSub, "world:npc_died")
      PubSub.subscribe(L1j.PubSub, "world:pc_joins")
      PubSub.subscribe(L1j.PubSub, "world:pc_leaves")
      PubSub.subscribe(L1j.PubSub, "world:pc_xp")
      PubSub.subscribe(L1j.PubSub, "world:chat")
      PubSub.subscribe(L1j.PubSub, "world:item_pickup")
      # Per-character whisper topic — only the owner of this character
      # subscribes to whispers addressed to them (or echoes of their own).
      PubSub.subscribe(L1j.PubSub, "whisper:#{id}")
    end

    char = L1jCore.Character.get(id)

    # Pull initial nearby entities (PCs + NPCs that live within
    # the AOIGrid near the spawn point).
    entities = initial_entities(char)

    socket =
      socket
      |> assign(
        character_id: id,
        entities: entities,
        self_id: id,
        tick: 0,
        hp: char_hp(char),
        max_hp: char_max_hp(char),
        level: char_level(char),
        xp: 0,
        log: [],
        chat_messages: [],
        inv_open: true,
        my_name: guest_name(id),
        debug_world: debug_world_snapshot(id)
      )

    # Push initial camera so the canvas hook centres on the
    # character's spawn position right away (not just after a move).
    if connected?(socket) and char do
      socket =
        push_event(socket, "camera", %{
          x: char.x,
          y: char.y,
          viewport_w: 1024,
          viewport_h: 768
        })

      socket = push_event(socket, "entities", %{entities: entities})
      {:ok, socket}
    else
      {:ok, socket}
    end
  end

  # 32-bit hex (4.29B space) — birthday-paradox boundaries are
  # far beyond any local dev demo, so we don't bother with retry.
  defp new_character_id do
    "pc_" <>
      (:rand.uniform(0xFFFFFFFF)
       |> Integer.to_string(16)
       |> String.downcase()
       |> String.pad_leading(8, "0"))
  end

  # Guest nickname = id without the pc_ prefix. Stable for the life
  # of the session, so chat whispers and entity labels never drift.
  defp guest_name(id), do: "Guest-" <> String.replace_prefix(id, "pc_", "")

  defp default_spawn_xy do
    # Try to keep the player where they were last seen, even if
    # the WebSocket id changes between sessions (reconnect, new
    # tab, etc). Falls back to the town_center zone centre on
    # the very first mount of the server's lifetime.
    case L1jCore.Persistence.load_last_pos() do
      {:ok, {x, y}} -> {x, y}
      :not_found ->
        case L1jCore.World.ZoneRegistry.get(:town_center) do
          nil -> {512.0, 384.0}
          zone -> L1jCore.World.Zone.centre(zone)
        end
    end
  end

  defp ensure_character(id, {x, y}) do
    # `start/1` (not `start_link`) — see L1jCore.Character.start/1
    # for the rationale. Using the unlinked variant means the
    # character GenServer survives GameLive disconnects, so the
    # next remount finds the existing state at its current
    # (x, y) instead of snapping back to the spawn point.
    case L1jCore.Character.start(id: id, x: x, y: y, name: guest_name(id)) do
      {:ok, _pid} -> {:ok, :ok}
      {:error, {:already_started, _pid}} -> {:ok, :ok}
    end
  end

  defp initial_entities(nil), do: %{}

  defp initial_entities(char) do
    # Map of id -> renderable entity. Includes self + nearby NPCs.
    me = %{
      char.id => %{
        id: char.id,
        name: char.name || "you",
        x: char.x,
        y: char.y,
        color: "#22c55e",
        hp: char.hp,
        max_hp: char.max_hp,
        level: char.level || 1
      }
    }

    nearby = nearby_npc_entities(char.x, char.y)

    Map.merge(me, nearby)
  end

  defp char_hp(nil), do: 100
  defp char_hp(char), do: char.hp

  defp char_max_hp(nil), do: 100
  defp char_max_hp(char), do: char.max_hp

  defp char_level(nil), do: 1
  defp char_level(char), do: char.level

  # ─── entity snapshot helpers ──────────────────────────────────────────────

  defp nearby_npc_entities(x, y) do
    # Look at the AOIGrid around (x, y) and resolve each nearby
    # NPC id back through the World.Registry to its full struct.
    x
    |> L1jCore.World.AOIGrid.nearby(y)
    |> Enum.filter(fn e -> is_binary(e.id) and String.starts_with?(e.id, "npc_") end)
    |> Enum.reduce(%{}, fn e, acc ->
      case L1jCore.World.Registry.lookup_npc(e.id) do
        nil ->
          acc

        pid when is_pid(pid) ->
          npc = GenServer.call(pid, :snapshot)

          Map.put(acc, npc.id, %{
            id: npc.id,
            name: npc.name,
            x: npc.x,
            y: npc.y,
            color: npc.color || "#f97316",
            hp: npc.hp,
            max_hp: npc.max_hp,
            level: npc.level || 1
          })

        _ ->
          acc
      end
    end)
  end

  defp refresh_entities(socket) do
    # Always start fresh from the local view: me + nearby NPCs.
    # The handle_info clauses (:pc_joined, :pc_moved, :pc_left) take
    # care of OTHER PCs — they merge into socket.assigns.entities
    # outside of this function. We just need to keep the local me
    # + nearby NPCs snapshot current on every world tick.
    char = L1jCore.Character.get(socket.assigns.self_id)
    me = me_entity(char)
    nearby = nearby_npc_entities(char)
    Map.merge(socket.assigns.entities, Map.merge(me, nearby))
  end

  defp me_entity(nil), do: %{}
  defp me_entity(char) do
    %{char.id => %{
      id: char.id,
      name: char.name || "you",
      x: char.x,
      y: char.y,
      color: "#22c55e",
      hp: char.hp,
      max_hp: char.max_hp,
      level: char.level || 1
    }}
  end

  defp nearby_npc_entities(nil), do: %{}
  defp nearby_npc_entities(char), do: nearby_npc_entities(char.x, char.y)

  defp distance_to(socket, npc_id) do
    case Map.get(socket.assigns.entities, npc_id) do
      nil ->
        nil

      %{x: nx, y: ny} ->
        char = L1jCore.Character.get(socket.assigns.self_id)

        if char do
          :math.sqrt((char.x - nx) ** 2 + (char.y - ny) ** 2)
        else
          nil
        end
    end
  end

  defp format_drops(drops) do
    drops
    |> Enum.map_join(", ", fn {id, n} -> "#{n}x #{id}" end)
  end

  defp update_log(socket, entry) do
    log = Enum.take([entry | socket.assigns.log], 5)
    assign(socket, log: log)
  end

  # Push a chat entry onto the rolling 30-deep chat log.
  defp push_chat(socket, entry) do
    msgs = Enum.take([entry | socket.assigns.chat_messages], 30)
    assign(socket, chat_messages: msgs)
  end

  defp time_string do
    {h, m, s} = :erlang.time()

    :io_lib.format("~2..0B:~2..0B:~2..0B", [h, m, s])
    |> List.to_string()
  end

  # Award XP + items + log entry to the local PC after a kill.
  defp apply_death_rewards(self_id, npc_id, drops, xp_reward, socket) do
    L1jCore.Character.gain_xp(self_id, xp_reward)
    add_drops_to_inventory(self_id, drops)

    log_entry = "{#{npc_id}} dropped #{format_drops(drops)} (+#{xp_reward} XP)"
    update_log(socket, log_entry)
  end

  defp add_drops_to_inventory(self_id, drops) do
    for {item_id, n} <- drops do
      add_single_drop(self_id, item_id, n)
    end
  end

  defp add_single_drop(self_id, item_id, n) do
    case L1jCore.Items.get(item_id) do
      {:ok, template} ->
        attrs = Map.merge(template, %{slot: Map.get(template, :slot, :bag_1), count: n})
        L1jCore.Character.add_item(self_id, attrs)

      :error ->
        :ok
    end
  end

  defp character_inventory(id) do
    case L1jCore.Character.get(id) do
      nil -> []
      char -> char.inventory
    end
  end

  # Dev-only: dump the live world state for diagnostic pages.
  # Returns a list of {id, x, y, zone} tuples plus the self PC position.
  defp debug_world_snapshot(self_id) do
    self_pos =
      case L1jCore.Character.get(self_id) do
        nil -> %{x: nil, y: nil}
        c -> %{x: c.x, y: c.y}
      end

    npcs =
      Registry.select(L1jCore.NPCRegistry, [{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2"}}]}])
      |> Enum.map(fn {id, pid} ->
        try do
          GenServer.call(pid, :snapshot, 200)
          |> then(fn s -> {id, s.x, s.y, Map.get(s, :zone, nil)} end)
        catch
          :exit, _ -> {id, :dead, :dead, :dead}
        end
      end)
      |> Enum.sort_by(fn {id, _, _, _} -> id end)

    zones =
      try do
        L1jCore.World.ZoneRegistry.all() |> Enum.map(& &1.id)
      catch
        _, _ -> []
      end

    %{self_pos: self_pos, npcs: npcs, zones: zones}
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
  def handle_event("mobile_move", params, socket), do: handle_event("key_move", params, socket)

  @impl true
  def handle_event("key_move", %{"key" => key}, socket) do
    {dx, dy} = arrow_delta(key)

    if dx != 0 or dy != 0 do
      id = socket.assigns.character_id
      L1jCore.Character.move(id, dx, dy)
      {:noreply, push_camera(socket, id)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("toggle_inventory", _, socket) do
    {:noreply, assign(socket, inv_open: not socket.assigns.inv_open)}
  end

  @impl true
  def handle_event("attack", %{"target_id" => tid}, socket) do
    L1jCore.Character.set_target(socket.assigns.character_id, tid)
    # Kick off the first strike; subsequent attacks come from
    # the NPC's AI counter-attack loop + the periodic Character
    # step loop.
    self_id = socket.assigns.character_id
    Task.start(fn -> L1jCore.Character.attack_target(self_id) end)

    {:noreply, socket}
  end

  @impl true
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

  @impl true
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

  # Global keyboard handler — `phx-window-keydown="key_move"` on
  # the game-root div dispatches here for every key press.
  # Returns (dx, dy) for a keyboard arrow key, or {0, 0} for
  # non-movement keys (so the handler can early-exit).
  defp arrow_delta("ArrowUp"), do: {0, -1}
  defp arrow_delta("ArrowDown"), do: {0, 1}
  defp arrow_delta("ArrowLeft"), do: {-1, 0}
  defp arrow_delta("ArrowRight"), do: {1, 0}
  defp arrow_delta(_), do: {0, 0}

  @impl true
  def handle_info({:moved, id, x, y}, socket) do
    entities = socket.assigns.entities
    me = Map.get(entities, id, %{id: id, name: id, color: "#9333ea"})

    entities =
      Map.put(entities, id, %{me | x: x, y: y, name: id, color: "#9333ea"})

    {:noreply,
     socket
     |> assign(entities: entities)
     |> push_event("entities", %{entities: entities})}
  end

  def handle_info({:npc_moved, id, x, y}, socket) do
    entities = socket.assigns.entities
    me = Map.get(entities, id, %{id: id, name: id, color: "#f97316"})

    entities =
      Map.put(entities, id, %{me | x: x, y: y, name: id, color: "#f97316"})

    {:noreply,
     socket
     |> assign(entities: entities)
     |> push_event("entities", %{entities: entities})}
  end

  def handle_info({:pc_moved, id, x, y}, socket) do
    entities = socket.assigns.entities

    # Carry the existing entity's name + colour across move updates so
    # the canvas label stays stable. pc_joined populated it first.
    # Self stays green; any other player keeps the colour set when
    # they joined.
    existing = Map.get(entities, id, %{})
    name = Map.get(existing, :name, id)
    color = Map.get(existing, :color, "#a855f7")

    entities =
      Map.put(entities, id, %{
        id: id,
        name: name,
        x: x,
        y: y,
        color: color
      })

    # IMPORTANT: write the new map back to socket.assigns.entities so
    # the next world_tick's refresh_entities sees the updated position.
    # Without this assign, refresh_entities would only know about
    # self + nearby NPCs and other PCs would appear to flicker.
    {:noreply,
     socket
     |> assign(entities: entities)
     |> push_event("entities", %{entities: entities})}
  end

  def handle_info({:pc_joined, snapshot}, socket) do
    # Ignore our own broadcast — we already added self in initial_entities.
    # The merge itself lives in L1jLive.EntitiesSync so the rules
    # (self-id skip, colour/name preservation) are unit-testable.
    case EntitiesSync.apply_pc_joined(
           socket.assigns.entities,
           socket.assigns.character_id,
           snapshot
         ) do
      :ignore ->
        {:noreply, socket}

      {:ok, entities} ->
        # Persist the new entities map to socket so the next
        # world_tick's refresh_entities sees the other PC.
        {:noreply,
         socket
         |> assign(entities: entities)
         |> push_event("entities", %{entities: entities})}
    end
  end

  def handle_info({:pc_left, id}, socket) do
    entities = EntitiesSync.apply_pc_left(socket.assigns.entities, id)

    {:noreply,
     socket
     |> assign(entities: entities)
     |> push_event("entities", %{entities: entities})}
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
    # Re-push the entity snapshot on each world tick so any NPCs
    # that wandered into view appear in the canvas. Also refresh
    # the debug-world panel so the on-page self/NPC coordinates
    # move in real time. AND push the camera every tick so the
    # fallback canvas (which listens for phx:camera) doesn't
    # have to wait for the next key_move to know where the
    # player is — otherwise the local dot would snap back to
    # the spawn position the moment a phx:entities event
    # arrived with no preceding phx:camera.
    entities = refresh_entities(socket)
    socket = push_event(socket, "entities", %{entities: entities})
    socket = push_camera(socket, socket.assigns.self_id)
    socket = assign(socket, debug_world: debug_world_snapshot(socket.assigns.self_id))
    {:noreply, socket}
  end

  def handle_info({:npc_died, npc_id, _x, _y, drops, xp_reward}, socket) do
    distance = distance_to(socket, npc_id) || 1_000.0
    self_id = socket.assigns.self_id

    socket =
      if distance <= 1_500.0 do
        apply_death_rewards(self_id, npc_id, drops, xp_reward, socket)
      else
        socket
      end

    # Remove the dead NPC from the rendered entities.
    entities = Map.delete(socket.assigns.entities, npc_id)

    {:noreply,
     socket |> assign(entities: entities) |> push_event("entities", %{entities: entities})}
  end

  def handle_info({:pc_xp, _id, xp, level}, socket) do
    socket = assign(socket, xp: xp, level: level)
    {:noreply, socket}
  end

  def handle_info({:chat, from, msg, time}, socket) do
    require Logger

    Logger.info(
      "GameLive chat recv: from=#{from} msg=#{inspect(msg)} count_before=#{length(socket.assigns.chat_messages)}"
    )

    entry = %{type: :chat, from: from, msg: msg, time: time}
    {:noreply, push_chat(socket, entry)}
  end

  def handle_info({:whisper, from, msg, time, target}, socket) do
    type =
      if from == socket.assigns[:my_name] || from == "익명의 모험자",
        do: :whisper_out,
        else: :whisper_in

    entry = %{
      type: type,
      from: from,
      to: target,
      msg: msg,
      time: time
    }

    {:noreply, push_chat(socket, entry)}
  end

  def handle_info({:item_pickup, _id, item_id, count}, socket) do
    entry = %{
      type: :system,
      from: "system",
      msg: "Picked up #{count}x #{item_id}",
      time: time_string()
    }

    {:noreply, push_chat(socket, entry)}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # Allow deep-linking into specific UI states.
  # Examples:
  #   /game?mode=whisper&whisper_target=pc_42
  @impl Phoenix.LiveView
  def handle_params(params, _url, socket) do
    mode =
      case Map.get(params, "mode") do
        "whisper" -> :whisper
        _ -> :all
      end

    target = Map.get(params, "whisper_target", "") |> to_string()

    {:noreply,
     assign(socket,
       initial_mode: mode,
       whisper_target: target
     )}
  end

  @impl true
  def render(assigns) do
    grid_w = 1024
    grid_h = 768

    xp = assigns.xp || 0
    level = assigns.level || 1
    xp_to_next = L1jCore.LevelCurve.xp_to_next(level)

    # Pull the character's TRUE world position (the @char struct
    # previously hard-coded x/y to (512, 384) which was stale and
    # caused HUD/Minimap to render at the wrong place even though
    # the canvas hook received the real coordinates via push_event).
    true_char = L1jCore.Character.get(assigns.character_id)

    char =
      Map.merge(
        %{
          name: "you",
          level: level,
          hp: assigns.hp || 100,
          max_hp: assigns.max_hp || 100,
          mp: 50,
          max_mp: 50,
          exp: xp,
          max_exp: xp_to_next,
          xp: xp,
          x: if(true_char, do: true_char.x, else: 512.0),
          y: if(true_char, do: true_char.y, else: 384.0)
        },
        build_char_map(assigns)
      )

    assigns =
      assign(assigns,
        grid_w: grid_w,
        grid_h: grid_h,
        char: char,
        dev_routes: @dev_routes
      )

    ~H"""
    <style>
      @media(max-width:900px){
        #game-root{height:100dvh;min-height:0;overflow:hidden}
        #game-root>header{flex:0 0 auto;padding:4px 8px}
        #game-root>main{min-height:0;flex:1}
        #game-root main>div:first-child{position:absolute;inset:0}
        #game-root main>div:first-child>div{width:100%;height:100%;border:0!important}
        #game-root{width:100vw!important;max-width:none!important}
        #game-root>header{height:62px!important;max-height:62px!important;overflow:hidden}
        #game-root>header>div{height:100%;min-width:0;gap:4px}
        #game-root>header>div>div:first-child{flex:1;min-width:0;max-width:55%}
        #game-root>header>div>div:last-child{max-width:40%;overflow:hidden}
        #game-root>main{width:100%;min-width:0;overflow:hidden}
        #game-root main>div:first-child{display:block!important;width:100%;height:100%}
        #game-root main>div:first-child>div{position:absolute!important;inset:0;width:100%!important;height:100%!important;max-width:none!important;max-height:none!important;overflow:hidden}
        #world{position:absolute!important;inset:0!important;display:block!important;width:100%!important;height:100%!important;max-width:none!important;max-height:none!important;object-fit:fill!important}
        #game-root>footer{height:56px!important;max-height:56px!important;overflow:hidden}
        #game-root>footer>div{min-height:0;overflow:hidden}
        #mobile-pad{bottom:8px;left:8px;transform:scale(.8);transform-origin:bottom left}
        @media(orientation:portrait){#game-root>header{height:85px!important;max-height:85px!important}}
        #inv-overlay{width:min(72vw,300px);height:100%;overflow:auto;z-index:40}
        #inv-overlay>*{max-width:100%}
        #game-root main>button{right:0!important;top:20%;width:36px!important;height:44px!important;z-index:45!important}
        #game-root>footer{flex:0 0 auto;max-height:24dvh;padding:2px 6px;gap:4px;overflow:auto}
        #game-root>footer>:first-child,#game-root>footer>:last-child{display:none}
        #game-root>footer>div{width:100%}
        #mobile-pad{display:grid!important;position:absolute;bottom:10px;left:10px;grid-template-columns:repeat(3,44px);grid-template-rows:repeat(3,44px);gap:2px;z-index:35}
        #mobile-pad button{background:#21190fbb;color:#f5d77a;border:1px solid #8b7b3a;border-radius:8px;font-size:22px;touch-action:manipulation}
      }
    </style>
    <div
      id="game-root"
      class="relative min-h-screen text-slate-100 flex flex-col bg-game overflow-hidden"
      phx-window-keydown="key_move"
    >
      <!-- Top bar: HUD with name + level orb + HP/MP/EXP bars -->
      <header
        class="px-4 py-2"
        style="background:
                 linear-gradient(180deg, rgba(40,30,18,0.92), rgba(15,10,6,0.92));
               border-bottom: 2px solid #8B7B3A;
               box-shadow:
                 inset 0 -1px 0 rgba(0,0,0,0.7),
                 0 2px 8px rgba(0,0,0,0.6);"
      >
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
              class="text-[11px] font-bold tracking-widest uppercase px-3 py-1 rounded transition"
              style="color: #DAA520;
                     font-family: serif;
                     text-shadow: 0 1px 1px rgba(0,0,0,0.9);
                     background: linear-gradient(180deg, rgba(60,45,28,0.5), rgba(20,15,8,0.5));
                     border: 1px solid rgba(218,165,32,0.5);
                     box-shadow:
                       inset 0 1px 0 rgba(255,215,0,0.25),
                       inset 0 -1px 0 rgba(0,0,0,0.5);"
            >
              ← 캐릭터
            </a>
          </div>
        </div>
      </header>

      <!-- Main canvas area: tile background + JS-rendered entities -->
      <main class="flex-1 relative overflow-hidden bg-game">
        <div class="absolute inset-0 flex items-center justify-center">
          <div
            class="relative"
            style="border: 3px solid #8B7B3A;
                   border-radius: 4px;
                   box-shadow:
                     inset 0 0 0 1px rgba(255,215,0,0.3),
                     0 0 32px rgba(0,0,0,0.85),
                     0 8px 24px rgba(0,0,0,0.8);"
          >
            <canvas
              id="world"
              phx-hook="GameCanvas"
              data-pc-id={@self_id}
              width={@grid_w}
              height={@grid_h}
              class="block"
            >
            </canvas>
            <!-- Tile-info overlay -->
            <div
              class="absolute top-2 left-2 text-[10px] tracking-wider"
              style="background: rgba(0,0,0,0.65);
                     border: 1px solid rgba(255,215,0,0.3);
                     border-radius: 2px;
                     padding: 2px 8px;
                     color: #DAA520;
                     font-family: serif;
                     text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
            >
              tile 32×32 · entities {map_size(@entities)}
            </div>
          </div>
        </div>

        <div id="mobile-pad" style="display:none">
          <button style="grid-column:2;grid-row:1" phx-click="mobile_move" phx-value-key="ArrowUp">▲</button>
          <button style="grid-column:1;grid-row:2" phx-click="mobile_move" phx-value-key="ArrowLeft">◀</button>
          <button style="grid-column:3;grid-row:2" phx-click="mobile_move" phx-value-key="ArrowRight">▶</button>
          <button style="grid-column:2;grid-row:3" phx-click="mobile_move" phx-value-key="ArrowDown">▼</button>
        </div>
        <%!-- Right-edge INV toggle button (fixed to viewport so it stays anchored
            regardless of any main width quirks in headless capture). --%>
        <button
          phx-click="toggle_inventory"
          title="Toggle Inventory (I)"
          class="flex items-center justify-center text-xs font-bold transition"
          style="position: fixed;
                 top: 50%;
                 right: 296px;
                 transform: translateY(-50%);
                 width: 28px;
                 height: 80px;
                 z-index: 30;
                 background:
                   linear-gradient(180deg, rgba(60,45,28,0.85), rgba(20,15,8,0.95));
                 border: 2px solid #8B7B3A;
                 border-right: none;
                 border-radius: 4px 0 0 4px;
                 box-shadow:
                   inset 0 1px 0 rgba(255,215,0,0.35),
                   inset 0 -1px 0 rgba(0,0,0,0.6),
                   -2px 0 6px rgba(0,0,0,0.6);
                 color: #DAA520;
                 font-family: serif;
                 text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
        >
          <span class="writing-vertical text-[10px] tracking-widest uppercase">
            {if @inv_open, do: "▶", else: "◀ INV"}
          </span>
        </button>

        <div
          id="inv-overlay"
          class={"absolute top-0 h-full z-10 transition-transform duration-200 " <>
            if @inv_open,
              do: "right-0 translate-x-0",
              else: "right-0 translate-x-full"}
        >
          <.live_component
            module={L1jLive.InventoryComponent}
            id="inv"
            character_id={@self_id}
            inventory={character_inventory(@self_id)}
          />
        </div>
      </main>

      <!-- Bottom HUD: status window + chat + hotkeys -->
      <footer
        class="px-4 py-2 flex items-end gap-3 shrink-0"
        style="background:
                 linear-gradient(180deg, rgba(15,10,6,0.92), rgba(40,30,18,0.92));
               border-top: 2px solid #8B7B3A;
               box-shadow:
                 inset 0 1px 0 rgba(0,0,0,0.7),
                 0 -2px 8px rgba(0,0,0,0.6);"
      >
        <.live_component
          module={L1jLive.StatusWindowComponent}
          id="status-window"
          character={@char}
        />

        <div class="flex-1 min-w-0 flex flex-col gap-1 overflow-hidden">
          <.live_component
            module={L1jLive.ChatBarComponent}
            id="chat-bar"
            messages={@chat_messages}
            log={@log}
            character_id={@self_id}
            my_name={@my_name}
            initial_mode={Map.get(assigns, :initial_mode, :all)}
            whisper_target={Map.get(assigns, :whisper_target, "")}
          />
        </div>

        <.live_component module={L1jLive.HotkeyBarComponent} id="hotkeys" />
      </footer>

      <%= if @dev_routes do %>
        <div
          id="debug-world"
          style="position:fixed; bottom:4px; right:4px; z-index:99;
                 background:rgba(0,0,0,0.85); color:#9CA3AF;
                 font:10px/1.3 monospace; padding:4px 8px;
                 border:1px solid #374151; border-radius:2px;
                 pointer-events:none; max-width:480px;"
        >
          <div style="color:#FCD34D; font-weight:bold;">
            self: <%= inspect(@debug_world.self_pos) %>
          </div>
          <div style="color:#A7F3D0;">
            zones: <%= inspect(@debug_world.zones) %>
          </div>
          <%= for {id, x, y, zone} <- @debug_world.npcs do %>
            <div>
              <%= id %>: (<%= inspect(x) %>, <%= inspect(y) %>) zone=<%= inspect(zone) %>
            </div>
          <% end %>
        </div>
      <% end %>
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
