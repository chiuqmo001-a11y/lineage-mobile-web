defmodule L1jLive.Router do
  use L1jLive, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {L1jLive.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", L1jLive do
    pipe_through :browser

    get "/", PageController, :home
    live "/game", GameLive
  end

  scope "/api", L1jLive do
    pipe_through :api
  end

  if Application.compile_env(:l1j_live, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through [:fetch_session, :protect_from_forgery]

      live_dashboard "/dashboard", metrics: L1jLive.Telemetry
    end
  end
end
