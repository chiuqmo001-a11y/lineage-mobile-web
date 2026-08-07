defmodule L1jLive.EntitiesSync do
  @moduledoc """
  Pure merge helpers for the GameLive entities map.

  Extracted from `L1jLive.GameLive` so we can unit-test the
  pc_joined / pc_left handling without booting the LiveView
  stack (and therefore without `lazy_html`, which currently
  pinches against Phoenix LiveView 1.2.x's DOM helpers).

  The input/output shape is deliberately `Map.t()` keyed by
  entity id, matching the existing `@entities` assign shape in
  `L1jLive.GameLive`.
  """

  @doc """
  Merge a `world:pc_joins` snapshot into the entities map.

  Returns `:ignore` when the snapshot is the local player's own
  spawn broadcast — we already added ourselves during mount, so
  re-adding would race with the disconnected/static render.
  Otherwise returns `{:ok, new_entities}` with the snapshot
  merged in (and pre-existing colour/level preserved if any).

  ## Examples

      iex> EntitiesSync.apply_pc_joined(%{}, "pc_self", %{id: "pc_other", name: "Guest-abc"})
      {:ok, %{"pc_other" => %{id: "pc_other", name: "Guest-abc", x: 0.0, y: 0.0, color: "#22c55e", hp: nil, max_hp: nil, level: 1}}}

      iex> EntitiesSync.apply_pc_joined(%{}, "pc_self", %{id: "pc_self"})
      :ignore
  """
  def apply_pc_joined(entities, self_id, snapshot) do
    if snapshot.id == self_id do
      :ignore
    else
      existing = Map.get(entities, snapshot.id, %{})

      # Snapshot fields win for the keys they actually carry —
      # prior entity keeps anything the snapshot didn't mention
      # (e.g. a colour override or a custom level).
      # `defaults` only carries the two fields we always render
      # so the merge never leaves `id`/`color` nil.
      fresh = Map.merge(defaults(snapshot), fields_from_snapshot(snapshot))
      merged = Map.merge(existing, fresh)

      {:ok, Map.put(entities, snapshot.id, merged)}
    end
  end

  @doc """
  Remove a `world:pc_leaves` id from the entities map.

  Missing ids are a no-op so callers don't need to gate on
  "the id was actually present". Always returns the updated
  map (never `{:ok, ...}`), matching the simpler shape this
  handler needs.

  ## Examples

      iex> EntitiesSync.apply_pc_left(%{"pc_a" => %{}}, "pc_a")
      %{}

      iex> EntitiesSync.apply_pc_left(%{"pc_a" => %{}}, "pc_b")
      %{"pc_a" => %{}}
  """
  def apply_pc_left(entities, id) do
    Map.delete(entities, id)
  end

  # ─── private ─────────────────────────────────────────────────────────────

  # Fields that always need a value so the renderer doesn't blow up.
  # `id`/`color` always render. `hp`/`max_hp` are explicitly
  # nil-defaulted (rather than falling through to a missing key)
  # so callers can pattern-match on `is_nil/1`. Coordinate and
  # level fields are intentionally NOT defaulted here: the prior
  # entity keeps those values when the snapshot omits them, which
  # is the right behaviour for a re-join that only carries a
  # subset of fields.
  defp defaults(snapshot) do
    # Other PCs render in a distinct purple tone (Tailwind's
    # purple-500). Self is the only one drawn in the green
    # selection colour (#22c55e) — that colour is set in
    # `GameLive.refresh_entities`, never in this defaults map.
    %{id: snapshot.id, color: "#a855f7", hp: nil, max_hp: nil}
  end

  # Whitelist of fields the snapshot is allowed to override. New
  # keys on the snapshot must be added here explicitly so the
  # merge doesn't accidentally leak unrelated data.
  defp fields_from_snapshot(snapshot) do
    Map.take(snapshot, [:name, :x, :y, :hp, :max_hp, :level])
  end
end
