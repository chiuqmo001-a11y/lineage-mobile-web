defmodule L1jLive.PageController do
  use L1jLive, :controller

  def home(conn, _params) do
    render(conn, :home, page: %{title: "l1j-web"})
  end
end
