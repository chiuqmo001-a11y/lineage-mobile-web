defmodule L1jLive.ChatBarComponent do
  @moduledoc """
  Bottom chat input bar with chat-mode tabs (Lawful / Text Field).
  """

  use L1jLive, :live_component

  attr(:id, :string, default: "chat")
  attr(:messages, :list, default: [])

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex-1 flex flex-col gap-1">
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
