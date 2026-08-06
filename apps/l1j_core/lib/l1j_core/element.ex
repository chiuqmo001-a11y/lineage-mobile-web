defmodule L1jCore.Element do
  @moduledoc """
  Element affinity system — fire / water / wind / earth.

  Each damage instance carries an optional `element` tag.
  The defender's `resistance` map (per-element factor in 0..1)
  reduces the damage:

      effective = damage * (1 - resistance[element] || 0)
  """

  @type element :: :fire | :water | :wind | :earth | :none
  @type resistances :: %{optional(element()) => float()}

  @elements [:none, :fire, :water, :wind, :earth]

  @doc "Apply element resistance to incoming damage."
  @spec apply(non_neg_integer(), element(), resistances()) :: non_neg_integer()
  def apply(damage, :none, _resistances), do: damage

  def apply(damage, element, resistances) when is_integer(damage) and element in @elements do
    factor = 1.0 - (Map.get(resistances, element, 0.0) || 0.0)
    factor |> max(0.0) |> min(2.0) |> Kernel.*(damage) |> trunc()
  end

  @doc "Element cycle: fire > wind > earth > water > fire"
  @spec strong_against(element()) :: element() | :none
  def strong_against(:fire), do: :wind
  def strong_against(:wind), do: :earth
  def strong_against(:earth), do: :water
  def strong_against(:water), do: :fire
  def strong_against(:none), do: :none

  @doc "Element cycle: fire < wind < earth < water < fire"
  @spec weak_against(element()) :: element() | :none
  def weak_against(:fire), do: :water
  def weak_against(:water), do: :earth
  def weak_against(:earth), do: :wind
  def weak_against(:wind), do: :fire
  def weak_against(:none), do: :none
end
