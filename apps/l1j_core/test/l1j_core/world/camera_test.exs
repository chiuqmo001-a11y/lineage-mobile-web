defmodule L1jCore.World.CameraTest do
  use ExUnit.Case, async: true

  alias L1jCore.World.Camera

  test "new/6 returns a centred camera (clamped to bounds)" do
    cam = Camera.new(500, 400, 1024, 768)
    # target_x = 500 < viewport_w/2 = 512, so it gets clamped to 512.
    # target_y = 400 > viewport_h/2 = 384, so it stays as 400.
    assert cam.target_x == 512
    assert cam.target_y == 400
    assert cam.viewport_w == 1024
    assert cam.viewport_h == 768
  end

  test "new/6 clamps target to world bounds" do
    cam = Camera.new(0, 0, 1024, 768, 4096, 4096)
    assert cam.target_x == 512
    assert cam.target_y == 384

    cam2 = Camera.new(5000, 5000, 1024, 768, 4096, 4096)
    assert cam2.target_x == 4096 - 512
    assert cam2.target_y == 4096 - 384
  end

  test "new/6 accepts targets well inside the world" do
    cam = Camera.new(2048, 2048, 1024, 768, 4096, 4096)
    assert cam.target_x == 2048.0
    assert cam.target_y == 2048.0
  end

  test "follow/3 re-centres and clamps" do
    cam = Camera.new(2048, 2048, 1024, 768, 4096, 4096)
    moved = Camera.follow(cam, 1500, 800)
    assert moved.target_x == 1500.0
    assert moved.target_y == 800.0

    edge = Camera.follow(cam, -100, -100)
    assert edge.target_x == 512
    assert edge.target_y == 384
  end

  test "world_to_screen/3 puts target at viewport centre" do
    cam = Camera.new(2048, 2048, 1024, 768)
    assert {512.0, 384.0} == Camera.world_to_screen(cam, 2048, 2048)
  end

  test "screen_to_world/3 inverts world_to_screen (within float tolerance)" do
    cam = Camera.new(2048, 2048, 1024, 768)
    {wsx, wsy} = Camera.world_to_screen(cam, 123.5, 456.7)
    {wx, wy} = Camera.screen_to_world(cam, wsx, wsy)
    assert_in_delta 123.5, wx, 1.0e-9
    assert_in_delta 456.7, wy, 1.0e-9
  end

  test "in_viewport?/3 reports correctly" do
    cam = Camera.new(2048, 2048, 1024, 768)
    assert Camera.in_viewport?(cam, 2048, 2048)
    assert Camera.in_viewport?(cam, 1700, 1700)
    refute Camera.in_viewport?(cam, -1000, -1000)
    refute Camera.in_viewport?(cam, 5000, 5000)
  end
end
