defmodule L1jCoreTest do
  use ExUnit.Case
  doctest L1jCore

  test "greets the world" do
    assert L1jCore.hello() == :world
  end
end
