defmodule L1jCore.ElementTest do
  use ExUnit.Case, async: true

  alias L1jCore.Element

  test "apply/3 with :none element is identity" do
    assert Element.apply(50, :none, %{fire: 0.5}) == 50
  end

  test "apply/3 with resistance 0.5 halves damage" do
    assert Element.apply(100, :fire, %{fire: 0.5}) == 50
  end

  test "apply/3 with resistance 1.0 zeroes damage" do
    assert Element.apply(100, :fire, %{fire: 1.0}) == 0
  end

  test "apply/3 with missing resistance uses 0 (full damage)" do
    assert Element.apply(80, :water, %{}) == 80
  end

  test "apply/3 clamps resistance to [0, 2] range" do
    # Negative resistance makes the defender vulnerable.
    assert Element.apply(100, :fire, %{fire: -0.5}) == 150
  end

  test "strong_against/1 cycle" do
    assert Element.strong_against(:fire) == :wind
    assert Element.strong_against(:water) == :fire
    assert Element.strong_against(:wind) == :earth
    assert Element.strong_against(:earth) == :water
  end

  test "weak_against/1 cycle" do
    assert Element.weak_against(:fire) == :water
    assert Element.weak_against(:water) == :earth
  end
end
