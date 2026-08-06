defmodule L1jLive.WebRTCControllerTest do
  use L1jLive.ConnCase, async: false

  alias Phoenix.PubSub

  describe "WebRTC signaling" do
    test "offer broadcasts to recipient topic", %{conn: conn} do
      PubSub.subscribe(L1j.PubSub, "webrtc:pc_b")

      conn = post(conn, ~p"/api/webrtc/offer", %{from: "pc_a", to: "pc_b", sdp: "v=0..."})
      assert conn.status == 204

      assert_received {"pc_a", {:offer, "pc_a", "v=0..."}}
    end

    test "answer broadcasts to recipient", %{conn: conn} do
      PubSub.subscribe(L1j.PubSub, "webrtc:pc_a")

      conn = post(conn, ~p"/api/webrtc/answer", %{from: "pc_b", to: "pc_a", sdp: "v=0..."})
      assert conn.status == 204

      assert_received {"pc_b", {:answer, "pc_b", "v=0..."}}
    end

    test "ice candidate forwarded", %{conn: conn} do
      PubSub.subscribe(L1j.PubSub, "webrtc:pc_b")

      conn =
        post(conn, ~p"/api/webrtc/ice", %{
          from: "pc_a",
          to: "pc_b",
          candidate: "candidate:1 1 udp ..."
        })

      assert conn.status == 204

      assert_received {"pc_a", {:ice, "pc_a", "candidate:1 1 udp ..."}}
    end

    test "malformed body returns 400", %{conn: conn} do
      conn = post(conn, ~p"/api/webrtc/offer", %{bogus: true})
      assert conn.status == 400
    end
  end
end
