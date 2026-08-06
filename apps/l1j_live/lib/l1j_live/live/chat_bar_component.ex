defmodule L1jLive.ChatBarComponent do
  @moduledoc """
  Bottom chat panel — combines a tabbed mode selector (All / Whisper),
  a scrollable message log, and a message input.

  Modes:
    * `:all`     — broadcast on `world:chat`. Every connected viewer sees it.
    * `:whisper` — point-to-point on `whisper:<target_id>`. Only the target
                   receives it; the sender also sees an echo so the player
                   can read what they sent.

  Logs are kept by the parent LiveView (`@messages` assign) and re-pushed
  on every chat-related handle_info. Each entry is a map:
      %{type: :chat | :whisper_in | :whisper_out | :system,
        from: String.t(),
        msg:  String.t(),
        time: String.t()     # HH:MM:SS}
  """

  use L1jLive, :live_component

  @impl true
  def mount(socket) do
    {:ok,
     socket
     |> assign(msg_input: "", pending_submit: false)}
  end

  @impl true
  def update(assigns, socket) do
    # Allow the parent to force an initial mode via attr, e.g. for
    # deep-linking straight into whisper view (?mode=whisper).
    initial_mode =
      case Map.get(assigns, :initial_mode, nil) do
        nil -> Map.get(assigns, :mode, :all)
        m when m in [:all, :whisper] -> m
        _ -> :all
      end

    {:ok,
     socket
     |> assign(
       id: assigns.id,
       character_id: assigns.character_id || "pc_unknown",
       messages: assigns[:messages] || [],
       mode: initial_mode,
       whisper_target: assigns[:whisper_target] || "",
       my_name: assigns[:my_name] || "익명의 모험자"
     )}
  end

  @impl true
  def handle_event("set_chat_mode", %{"mode" => mode}, socket) do
    # Whitelist to avoid `String.to_atom` on raw user input.
    next =
      case mode do
        "all" -> :all
        "whisper" -> :whisper
        _ -> socket.assigns.mode
      end

    {:noreply, assign(socket, mode: next)}
  end

  def handle_event("set_whisper_target", %{"target" => target}, socket) do
    {:noreply, assign(socket, whisper_target: String.trim(target))}
  end

  # Sync the input's value to server-side state so that the "Enter"
  # button — which uses `type="button"` to avoid double-firing with
  # the form's submit handler — can broadcast the current value
  # without needing to capture the input from the DOM directly.
  def handle_event("chat_typed", %{"msg" => msg}, socket) do
    {:noreply, assign(socket, msg_input: msg || "")}
  end

  def handle_event("chat_typed", _params, socket), do: {:noreply, socket}

  # Click path: button is `type="button"` and dispatches the live event
  # directly using the last value cached by `chat_typed`.
  def handle_event("send_chat_click", _params, socket) do
    broadcast_and_clear(socket, socket.assigns.msg_input)
  end

  # Form submit path: Enter key inside `<input>` triggers this, with
  # the typed value in `msg`.
  def handle_event("submit_chat", %{"msg" => msg}, socket)
      when is_binary(msg) and byte_size(msg) > 0 do
    broadcast_and_clear(socket, msg)
  end

  def handle_event("submit_chat", _params, socket), do: {:noreply, socket}

  defp broadcast_and_clear(socket, raw_msg) do
    msg = raw_msg |> to_string() |> String.trim()

    if byte_size(msg) > 0 do
      from = socket.assigns.my_name
      time = time_string()

      case socket.assigns.mode do
        :all ->
          Phoenix.PubSub.broadcast(L1j.PubSub, "world:chat", {:chat, from, msg, time})

        :whisper ->
          target = socket.assigns.whisper_target

          if byte_size(target) > 0 do
            # Whisper is delivered to (a) the target's personal topic and
            # (b) the sender's own topic, so the sender also sees an echo.
            Phoenix.PubSub.broadcast(
              L1j.PubSub,
              "whisper:#{target}",
              {:whisper, from, msg, time, target}
            )

            Phoenix.PubSub.broadcast(
              L1j.PubSub,
              "whisper:#{socket.assigns.character_id}",
              {:whisper, from, msg, time, target}
            )
          end
      end
    end

    {:noreply,
     socket
     |> push_event("clear_input", %{})
     |> assign(msg_input: "")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex-1 flex flex-col gap-1 min-w-0">
      <%!-- Mode tabs (All / Whisper) --%>
      <div class="flex items-end gap-1">
        <button
          type="button"
          phx-click="set_chat_mode"
          phx-value-mode="all"
          phx-target={@myself}
          class="text-[10px] font-bold tracking-widest uppercase transition"
          style={tab_style(@mode == :all)}
        >
          All
        </button>
        <button
          type="button"
          phx-click="set_chat_mode"
          phx-value-mode="whisper"
          phx-target={@myself}
          class="text-[10px] font-bold tracking-widest uppercase transition"
          style={tab_style(@mode == :whisper)}
        >
          Whisper
        </button>

        <%= if @mode == :whisper do %>
          <input
            type="text"
            value={@whisper_target}
            phx-change="set_whisper_target"
            phx-target={@myself}
            name="target"
            placeholder="받는 사람 이름..."
            autocomplete="off"
            class="flex-1 h-[22px] px-2 text-[10px] outline-none"
            style="background: rgba(15,10,6,0.7);
                   border: 1px solid rgba(218,165,32,0.4);
                   border-bottom: none;
                   border-radius: 2px 2px 0 0;
                   color: #93c5fd;
                   font-family: serif;
                   text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
          />
        <% else %>
          <div class="flex-1"></div>
        <% end %>
      </div>

      <%!-- Chat log (scrollable, last 30 messages) --%>
      <div
        id="chat-log"
        phx-update="ignore"
        class="flex flex-col-reverse overflow-y-auto px-2 py-1 text-[11px] leading-snug"
        style="height: 160px;
               border: 1px solid rgba(218,165,32,0.35);
               border-top: none;
               background:
                 linear-gradient(180deg, rgba(40,30,18,0.85), rgba(15,10,6,0.85));
               box-shadow:
                 inset 0 1px 0 rgba(255,215,0,0.2),
                 inset 0 -1px 0 rgba(0,0,0,0.5);
               color: #DAA520;
               font-family: serif;"
      >
        <%= for entry <- @messages do %>
          <div class={row_class(entry.type)}>
            <% {prefix, prefix_color} = row_prefix(entry, @mode) %>
            <span style={prefix_color}>{prefix}</span>
            <span class={msg_class(entry.type)} style={msg_style(entry.type)}>{entry.msg}</span>
          </div>
        <% end %>

        <%= if @messages == [] do %>
          <div class="text-[10px] italic" style="color: rgba(218,165,32,0.45);">
            채팅 로그가 비어 있습니다...
          </div>
        <% end %>
      </div>

      <%!-- Input form --%>
      <form
        phx-submit="submit_chat"
        phx-target={@myself}
        class="flex items-center px-3 h-9"
        style="background:
                 linear-gradient(180deg, rgba(40,30,18,0.85), rgba(15,10,6,0.85));
               border: 1px solid rgba(218,165,32,0.4);
               border-radius: 0 3px 3px 3px;
               box-shadow:
                 inset 0 1px 0 rgba(255,215,0,0.2),
                 inset 0 -1px 0 rgba(0,0,0,0.5);"
      >
        <input
          type="text"
          name="msg"
          placeholder={
            if @mode == :whisper,
              do: "✉ 귓속말을 입력하세요...",
              else: "캐릭터 또는 단어 내리티다..."
          }
          autocomplete="off"
          phx-change="chat_typed"
          phx-target={@myself}
          class="flex-1 bg-transparent border-none outline-none text-[12px]"
          style={input_style(@mode)}
        />
        <button
          type="button"
          phx-click="send_chat_click"
          phx-target={@myself}
          class="ml-2 px-3 text-[10px] font-bold tracking-widest uppercase rounded"
          style="color: #DAA520;
                 font-family: serif;
                 background: linear-gradient(180deg, rgba(60,45,28,0.5), rgba(20,15,8,0.5));
                 border: 1px solid rgba(218,165,32,0.5);
                 text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
        >
          Enter
        </button>
      </form>
    </div>
    """
  end

  # ---- helpers ----

  # Active tab vs inactive tab style. Active = gold glow; inactive = muted.
  defp tab_style(true) do
    "width: 60px; height: 22px;" <>
      "background: linear-gradient(180deg, #2D2418 0%, #1A1208 100%);" <>
      "border: 1px solid #DAA520;" <>
      "border-bottom: none;" <>
      "border-radius: 2px 2px 0 0;" <>
      "box-shadow: inset 0 1px 0 rgba(255,215,0,0.3);" <>
      "color: #DAA520;" <>
      "text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
  end

  defp tab_style(false) do
    "width: 60px; height: 22px;" <>
      "background: rgba(15,10,6,0.7);" <>
      "border: 1px solid rgba(139,123,58,0.5);" <>
      "border-bottom: none;" <>
      "border-radius: 2px 2px 0 0;" <>
      "color: #8B7B3A;"
  end

  # Per-entry CSS class for the row container.
  defp row_class(:chat), do: "flex gap-1 items-baseline"
  defp row_class(:whisper_in), do: "flex gap-1 items-baseline"
  defp row_class(:whisper_out), do: "flex gap-1 items-baseline"
  defp row_class(:system), do: "flex gap-1 items-baseline"

  # Per-type message body styling — gold for normal chat, blue for
  # whispers (incoming cyan, outgoing muted blue), green for system.
  defp msg_class(:chat),
    do: "truncate"

  defp msg_class(:whisper_in),
    do: "truncate"

  defp msg_class(:whisper_out),
    do: "truncate italic"

  defp msg_class(:system),
    do: "truncate italic"

  defp msg_style(:chat) do
    "color: #f1f5f9;"
  end

  defp msg_style(:whisper_in) do
    "color: #93c5fd;"
  end

  defp msg_style(:whisper_out) do
    "color: #c4b5fd;"
  end

  defp msg_style(:system) do
    "color: #86efac;"
  end

  defp prefix_style(:chat), do: "color: #DAA520;"
  defp prefix_style(:whisper_in), do: "color: #5eead4;"
  defp prefix_style(:whisper_out), do: "color: #c4b5fd;"
  defp prefix_style(:system), do: "color: #86efac;"

  defp row_prefix(entry, _mode) do
    t = Map.get(entry, :time, "")

    case entry do
      %{type: :chat, from: from} ->
        {"[#{t}] #{from}> ", prefix_style(:chat)}

      %{type: :whisper_in, from: from} ->
        {"[#{t}] ✉ #{from}> ", prefix_style(:whisper_in)}

      %{type: :whisper_out, to: to} ->
        {"[#{t}] ✉ to #{to}> ", prefix_style(:whisper_out)}

      %{type: :system} ->
        {"[#{t}] ⓘ ", prefix_style(:system)}

      _ ->
        {"", ""}
    end
  end

  # Style the input box differently per mode.
  defp input_style(:whisper) do
    "color: #93c5fd; font-family: serif; text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
  end

  defp input_style(_) do
    "color: #DAA520; font-family: serif; text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
  end

  defp time_string do
    {h, m, s} = :erlang.time()

    :io_lib.format("~2..0B:~2..0B:~2..0B", [h, m, s])
    |> List.to_string()
  end
end
