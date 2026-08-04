defmodule L1jLive.HomeLive do
  @moduledoc """
  Landing page LiveView. Server-rendered first paint, then interactive
  countdown to a session that auto-redirects to /game.
  """

  use L1jLive, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Process.send_after(self(), :tick, 1_000)
    end

    {:ok,
     assign(socket,
       now: DateTime.utc_now(),
       pc_count: 0
     )}
  end

  @impl true
  def handle_info(:tick, socket) do
    Process.send_after(self(), :tick, 1_000)
    {:noreply, assign(socket, now: DateTime.utc_now())}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def handle_event("enter", _params, socket) do
    {:noreply, push_navigate(socket, to: "/game")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen flex flex-col items-center justify-center p-8 text-center">
      <h1 class="text-5xl font-bold mb-4">🐉 l1j-web</h1>
      <p class="text-slate-400 mb-8 max-w-xl">
        Lineage 1 영감을 받은, 브라우저 기반 MMORPG 서버.
        <br />Elixir + Phoenix LiveView + Phoenix Channels.
      </p>

      <.link navigate={~p"/game"} class="px-6 py-3 bg-purple-600 hover:bg-purple-500 rounded-lg font-semibold transition">
        게임 시작 →
      </.link>

      <div class="text-slate-500 text-sm mt-12 space-y-1">
        <div>BEAM {System.version()} · Phoenix {Application.spec(:phoenix, :vsn)}</div>
        <div>UTC: {Calendar.strftime(@now, "%Y-%m-%d %H:%M:%S")}</div>
      </div>
    </div>
    """
  end
end
