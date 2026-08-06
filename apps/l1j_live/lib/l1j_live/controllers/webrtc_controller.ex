defmodule L1jLive.WebRTCController do
  @moduledoc """
  Minimal WebRTC signaling endpoint.

  Two clients POST their SDP/ICE to each other through this server.
  Once connected, the actual game-state delta can flow over a
  WebRTC DataChannel — bypassing the server-side PubSub for
  latency-sensitive messages (movement, particle effects, etc.).

  For now this is a single-room rendezvous point:
    POST /webrtc/offer   {from, to, sdp}   → broadcast to "to"
    POST /webrtc/answer  {from, to, sdp}   → broadcast to "to"
    POST /webrtc/ice     {from, to, candidate} → broadcast to "to"

  All clients subscribed to the "to" topic receive the message.
  """

  use L1jLive, :controller

  alias Phoenix.PubSub

  @topic_prefix "webrtc:"

  def offer(conn, %{"from" => from, "to" => to, "sdp" => sdp}) do
    forward(conn, from, to, {:offer, from, sdp})
  end

  def offer(conn, _params), do: send_resp(conn, 400, "")

  def answer(conn, %{"from" => from, "to" => to, "sdp" => sdp}) do
    forward(conn, from, to, {:answer, from, sdp})
  end

  def answer(conn, _params), do: send_resp(conn, 400, "")

  def ice(conn, %{"from" => from, "to" => to, "candidate" => candidate}) do
    forward(conn, from, to, {:ice, from, candidate})
  end

  def ice(conn, _params), do: send_resp(conn, 400, "")

  defp forward(conn, from, to, payload) do
    PubSub.broadcast(L1j.PubSub, topic_for(to), {from, payload})

    conn
    |> put_resp_header("access-control-allow-origin", "*")
    |> send_resp(204, "")
  end

  defp topic_for(to), do: @topic_prefix <> to
end
