defmodule L1jLive.Router do
  use L1jLive, :router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  pipeline :browser_with_layout do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {L1jLive.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  pipeline :api do
    plug(:accepts, ["json"])
    plug(Plug.Parsers, parsers: [:json], pass: ["*/*"], json_decoder: Phoenix.json_library())
  end

  # Controllers use the root layout (no LiveView involvement)
  scope "/", L1jLive do
    pipe_through(:browser_with_layout)

    get("/", PageController, :home)
    get("/signup", AccountsController, :render_signup)
    post("/signup", AccountsController, :signup)
  end

  # LiveView pages handle their own layout via `use L1jLive, :live_view`
  scope "/", L1jLive do
    pipe_through(:browser)

    live("/home_live", HomeLive)
    live("/characters", CharacterSelectLive)
  end

  # `/game` lives in its own live_session so the router can attach
  # a session: callback. The callback runs in the Plug stage, which
  # is the only place Phoenix LiveView actually persists session
  # writes to the cookie. See `L1jLive.Session` for how the
  # character_id is minted / reused.
  scope "/", L1jLive do
    pipe_through(:browser)

    live_session :game, session: {L1jLive.Session, :build, []} do
      live("/game", GameLive)
    end
  end

  scope "/api", L1jLive do
    pipe_through(:api)
    post("/move", ApiController, :move)
    post("/webrtc/offer", WebRTCController, :offer)
    post("/webrtc/answer", WebRTCController, :answer)
    post("/webrtc/ice", WebRTCController, :ice)
  end

  if Application.compile_env(:l1j_live, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through([:fetch_session, :protect_from_forgery])

      live_dashboard("/dashboard", metrics: L1jLive.Telemetry)
    end
  end
end
