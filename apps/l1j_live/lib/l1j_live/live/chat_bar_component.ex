defmodule L1jLive.ChatBarComponent do
  @moduledoc """
  Bottom chat input bar with chat-mode tabs (Lawful / Text Field).

  Self-contained LiveComponent. When the user submits a chat
  message it broadcasts on `world:chat`. The parent LiveView
  subscribes to that topic and appends incoming messages to its
  own chat log assign, then re-renders this component.

  `handle_info` is intentionally not used here because it's not
  supported in LiveComponent — see Phoenix LiveView docs.
  """

  use L1jLive, :live_component

  @impl true
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(
       id: assigns.id,
       messages: assigns[:messages] || [],
       log: assigns[:log] || []
     )}
  end

  @impl true
  def handle_event("submit_chat", %{"msg" => msg}, socket)
      when is_binary(msg) and byte_size(msg) > 0 do
    Phoenix.PubSub.broadcast(L1j.PubSub, "world:chat", {:chat, msg})

    {:noreply,
     socket
     |> push_event("clear_input", %{})}
  end

  def handle_event("submit_chat", _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex-1 flex flex-col gap-1 min-w-0">
      <%= if @log != [] do %>
        <div
          class="px-2 py-1 max-h-12 overflow-hidden text-[10px]"
          style="border: 1px solid rgba(218,165,32,0.35);
                 border-radius: 3px;
                 background:
                   linear-gradient(180deg, rgba(40,30,18,0.85), rgba(15,10,6,0.85));
                 box-shadow:
                   inset 0 1px 0 rgba(255,215,0,0.25),
                   inset 0 -1px 0 rgba(0,0,0,0.5);
                 color: #B8860B;
                 font-family: serif;"
        >
          <%= for entry <- Enum.take(Enum.reverse(@log), 3) do %>
            <div class="flex gap-1 items-baseline">
              <span style="color: #DAA520;">▸</span>
              <span class="truncate">{entry}</span>
            </div>
          <% end %>
        </div>
      <% end %>

      <div class="flex items-end gap-1">
        <div
          class="flex items-center justify-center text-[10px] font-bold tracking-widest uppercase"
          style="width: 80px; height: 22px;
                 background: rgba(15,10,6,0.7);
                 border: 1px solid rgba(139,123,58,0.5);
                 border-radius: 2px 2px 0 0;
                 color: #8B7B3A;
                 font-family: serif;">
          Lawful
        </div>
        <div
          class="flex items-center justify-center text-[10px] font-bold tracking-widest uppercase"
          style="width: 80px; height: 22px;
                 background: linear-gradient(180deg, #2D2418 0%, #1A1208 100%);
                 border: 1px solid #DAA520;
                 border-bottom: none;
                 border-radius: 2px 2px 0 0;
                 box-shadow: inset 0 1px 0 rgba(255,215,0,0.3);
                 color: #DAA520;
                 font-family: serif;
                 text-shadow: 0 1px 1px rgba(0,0,0,0.9);">
          Text Field
        </div>
      </div>

      <form
        phx-submit="submit_chat"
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
          placeholder="캐릭터 또는 단어 내리티다..."
          autocomplete="off"
          class="flex-1 bg-transparent border-none outline-none text-[12px]"
          style="color: #DAA520;
                 font-family: serif;
                 text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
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
      </form>

      <%= if @messages != [] do %>
        <div class="text-[10px] px-2 space-y-0.5 max-h-10 overflow-hidden"
             style="color: #B8860B; font-family: serif;">
          <%= for msg <- Enum.take(@messages, 3) do %>
            <div class="truncate">▸ {msg}</div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end
end