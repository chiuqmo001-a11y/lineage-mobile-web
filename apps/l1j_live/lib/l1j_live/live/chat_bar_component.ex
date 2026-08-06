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
    <div class="flex-1 flex flex-col gap-1">
      <%= if @log != [] do %>
        <div class="gold-frame px-2 py-1 max-h-12 overflow-hidden text-[11px] gold-faded-text">
          <%= for entry <- Enum.take(Enum.reverse(@log), 3) do %>
            <div>• {entry}</div>
          <% end %>
        </div>
      <% end %>

      <div class="flex items-end gap-1">
        <div class="tab-inactive w-32 h-7 flex items-center justify-center text-[11px] gold-faded-text">
          Lawful
        </div>
        <div class="tab-active w-32 h-7 flex items-center justify-center text-[11px] gold-text">
          Text Field
        </div>
      </div>

      <form
        phx-submit="submit_chat"
        class="chat-input-bg flex items-center px-4 h-12"
      >
        <input
          type="text"
          name="msg"
          placeholder="캐릭터 또는 단어 내리티다..."
          autocomplete="off"
          class="flex-1 bg-transparent border-none outline-none text-[13px] gold-text placeholder:text-yellow-700/50"
        />
        <button
          type="submit"
          class="ml-2 px-3 py-1 gold-text text-xs hover:underline"
        >
          Enter
        </button>
      </form>

      <%= if @messages != [] do %>
        <div class="text-[10px] gold-faded-text px-2 space-y-0.5 max-h-12 overflow-hidden">
          <%= for msg <- Enum.take(@messages, 3) do %>
            <div>{msg}</div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end
end
