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
  def update(assigns, socket) do
    require Logger

    initial_mode =
      case Map.get(assigns, :initial_mode, nil) do
        nil -> Map.get(assigns, :mode, :all)
        m when m in [:all, :whisper] -> m
        _ -> :all
      end

    incoming = assigns[:messages] || []
    current = Map.get(socket.assigns, :messages, [])

    Logger.info(
      "ChatBar.update: incoming=#{inspect(length(incoming))} current=#{inspect(length(current))}"
    )

    {:ok,
     socket
     |> assign(
       id: assigns.id,
       character_id: assigns.character_id || "pc_unknown",
       messages: incoming,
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

  def handle_event("submit_chat", %{"msg" => msg}, socket)
      when is_binary(msg) and byte_size(msg) > 0 do
    msg = String.trim(msg)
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

    {:noreply, push_event(socket, "clear_input", %{})}
  end

  def handle_event("submit_chat", _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex-1 flex flex-col gap-1 min-w-0">
      <%!-- Mode tabs (All / Whisper). In whisper mode the target input
          that follows is rendered INSIDE the chat <form> below — LiveView
          1.2+ requires form events (phx-*) to target an input nested in a
          form, otherwise pushInput throws "form events require the input
          to be inside a form". --%>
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

        <div class="flex-1"></div>
      </div>

      <%!-- Chat log (scrollable, last 30 messages).
          phx-update is intentionally NOT "ignore" — LiveView MUST diff and
          insert new entries here. We use `flex-direction: column-reverse`
          (inline style) so the newest entry sits at the visual bottom;
          `margin-bottom: 4px` on each entry provides the inter-message gap.
          Note: this project's CSS is hand-rolled — Tailwind utilities like
          `flex-col-reverse`, `gap-y-1`, `break-words`, `tracking-wide`,
          `pl-1` are NOT defined, so we use inline styles instead. --%>
      <div
        id="chat-log"
        class="flex overflow-y-auto px-2 py-1 text-[11px]"
        style="height: 160px;
               flex-direction: column-reverse;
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
          <div style="margin-bottom: 4px; line-height: 1.25;">
            <% {prefix, prefix_color} = row_prefix(entry, @mode) %>
            <div style={"#{prefix_color} font-size: 10px; letter-spacing: 0.025em;"}>
              {prefix}
            </div>
            <div
              class={"#{msg_class(entry.type)}"}
              style={"#{msg_style(entry.type)} padding-left: 6px; overflow-wrap: anywhere;"}
            >{entry.msg}</div>
          </div>
        <% end %>

        <%= if @messages == [] do %>
          <div class="text-[10px] italic" style="color: rgba(218,165,32,0.45);">
            채팅 로그가 비어 있습니다...
          </div>
        <% end %>
      </div>

      <%!-- Input form — wraps BOTH the whisper target input (when applicable)
          and the message input. Both inputs must live inside a <form> for
          LiveView 1.2+ pushInput to accept phx-* events. --%>
      <form
        phx-submit="submit_chat"
        phx-target={@myself}
        class="flex flex-col"
        style="border: 1px solid rgba(218,165,32,0.4);
               border-radius: 0 3px 3px 3px;
               box-shadow:
                 inset 0 1px 0 rgba(255,215,0,0.2),
                 inset 0 -1px 0 rgba(0,0,0,0.5);"
      >
        <%= if @mode == :whisper do %>
          <input
            type="text"
            value={@whisper_target}
            phx-change="set_whisper_target"
            phx-target={@myself}
            name="target"
            placeholder="받는 사람 이름..."
            autocomplete="off"
            class="h-[22px] px-3 text-[11px] outline-none"
            style="background: rgba(15,10,6,0.75);
                   border-bottom: 1px solid rgba(218,165,32,0.3);
                   border-radius: 3px 3px 0 0;
                   color: #93c5fd;
                   font-family: serif;
                   text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
          />
        <% end %>

        <div
          class="flex items-center px-3 h-9"
          style="background:
                   linear-gradient(180deg, rgba(40,30,18,0.85), rgba(15,10,6,0.85));"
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
            class="flex-1 bg-transparent border-none outline-none text-[12px]"
            style={input_style(@mode)}
          />
          <button
            type="submit"
            class="ml-2 px-3 text-[10px] font-bold tracking-widest uppercase rounded"
            style="color: #DAA520;
                   font-family: serif;
                   background: linear-gradient(180deg, rgba(60,45,28,0.5), rgba(20,15,8,0.5));
                   border: 1px solid rgba(218,165,32,0.5);
                   text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
          >
            Enter
          </button>
        </div>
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

  # Per-type message body styling — gold for normal chat, blue for
  # whispers (incoming cyan, outgoing muted blue), green for system.
  # Long-word wrapping is applied inline via `overflow-wrap: anywhere`
  # in the template (the `break-words` Tailwind utility is not defined
  # in this project's hand-rolled CSS).
  defp msg_class(:chat), do: ""

  defp msg_class(:whisper_in), do: ""

  defp msg_class(:whisper_out), do: "italic"

  defp msg_class(:system), do: "italic"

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
