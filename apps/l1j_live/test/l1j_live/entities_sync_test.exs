defmodule L1jLive.EntitiesSyncTest do
  @moduledoc """
  Coverage for `L1jLive.EntitiesSync` — the pure merge helpers
  extracted from `L1jLive.GameLive`'s pc_joined / pc_left
  handlers. Async-safe: the helpers don't touch any process
  state, so multiple test files can run concurrently.
  """

  use ExUnit.Case, async: true

  alias L1jLive.EntitiesSync

  describe "apply_pc_joined/3" do
    test "ignores the local player's own spawn broadcast" do
      assert EntitiesSync.apply_pc_joined(%{}, "pc_self", %{id: "pc_self"}) == :ignore

      # Even if other fields would otherwise change the merge,
      # self-id short-circuits before any merge happens.
      assert EntitiesSync.apply_pc_joined(
               %{"pc_self" => %{overridden: true}},
               "pc_self",
               %{id: "pc_self", name: "Guest-self"}
             ) == :ignore
    end

    test "adds a brand-new PC with default fields" do
      snapshot = %{
        id: "pc_other",
        name: "Guest-abc",
        x: 100.0,
        y: 200.0,
        hp: 80,
        max_hp: 100,
        level: 3
      }

      assert {:ok, entities} = EntitiesSync.apply_pc_joined(%{}, "pc_self", snapshot)

      assert entities == %{
               "pc_other" => %{
                 id: "pc_other",
                 name: "Guest-abc",
                 x: 100.0,
                 y: 200.0,
                 color: "#22c55e",
                 hp: 80,
                 max_hp: 100,
                 level: 3
               }
             }
    end

    test "preserves the prior entity's fields on re-join" do
      # Imagine the remote PC left and rejoined: we keep their
      # stable attributes (e.g. a colour override) and only
      # refresh what's in the snapshot.
      prior = %{
        "pc_other" => %{
          id: "pc_other",
          name: "Guest-abc",
          x: 0.0,
          y: 0.0,
          color: "#22c55e",
          hp: 100,
          max_hp: 100,
          level: 5
        }
      }

      snapshot = %{id: "pc_other", name: "Guest-abc", x: 300.0, y: 400.0, hp: 90, max_hp: 100}

      assert {:ok, entities} = EntitiesSync.apply_pc_joined(prior, "pc_self", snapshot)

      # New coordinates are merged in via Map.merge (snapshot wins
      # over prior defaults), but missing fields (level, colour)
      # keep their prior values.
      assert entities["pc_other"].x == 300.0
      assert entities["pc_other"].y == 400.0
      assert entities["pc_other"].hp == 90
      assert entities["pc_other"].level == 5
      assert entities["pc_other"].color == "#22c55e"
    end

    test "guarantees id/color/hp/max_hp on a bare snapshot" do
      # The merge always renders `id`, `color`, and explicit
      # hp/max_hp keys (nil when unknown) so callers can pattern
      # match without guarding each access. Coordinate and level
      # fields are intentionally NOT defaulted — those come from
      # the prior entity or from a snapshot that explicitly
      # carries them, which keeps "re-join preserves level"
      # consistent with "no prior entity → no level".
      assert {:ok, entities} =
               EntitiesSync.apply_pc_joined(%{}, "pc_self", %{id: "pc_min"})

      e = entities["pc_min"]
      assert e.id == "pc_min"
      assert e.color == "#22c55e"
      assert Map.has_key?(e, :hp) and is_nil(e.hp)
      assert Map.has_key?(e, :max_hp) and is_nil(e.max_hp)
      refute Map.has_key?(e, :x)
      refute Map.has_key?(e, :y)
      refute Map.has_key?(e, :level)
    end

    test "leaves unrelated entities untouched" do
      initial = %{
        "pc_a" => %{id: "pc_a", name: "Guest-a", x: 1.0, y: 1.0, color: "#22c55e"},
        "npc_b" => %{id: "npc_b", name: "Orc", x: 50.0, y: 50.0, color: "#f97316"}
      }

      assert {:ok, entities} =
               EntitiesSync.apply_pc_joined(initial, "pc_self", %{
                 id: "pc_c",
                 name: "Guest-c"
               })

      # pc_a and npc_b are bit-identical.
      assert entities["pc_a"] == initial["pc_a"]
      assert entities["npc_b"] == initial["npc_b"]
      assert Map.has_key?(entities, "pc_c")
    end
  end

  describe "apply_pc_left/2" do
    test "removes the id from the entities map" do
      initial = %{"pc_a" => %{id: "pc_a"}, "pc_b" => %{id: "pc_b"}}

      assert EntitiesSync.apply_pc_left(initial, "pc_a") == %{"pc_b" => %{id: "pc_b"}}
    end

    test "is a no-op when the id is missing" do
      initial = %{"pc_a" => %{id: "pc_a"}}
      assert EntitiesSync.apply_pc_left(initial, "pc_ghost") == initial
    end

    test "handles an empty entities map" do
      assert EntitiesSync.apply_pc_left(%{}, "pc_a") == %{}
    end

    test "preserves NPCs and other entity kinds" do
      initial = %{
        "pc_a" => %{id: "pc_a"},
        "npc_b" => %{id: "npc_b", color: "#f97316"}
      }

      assert EntitiesSync.apply_pc_left(initial, "pc_a") == %{
               "npc_b" => %{id: "npc_b", color: "#f97316"}
             }
    end
  end
end
