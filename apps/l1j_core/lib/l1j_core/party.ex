defmodule L1jCore.Party do
  @moduledoc """
  Party (chat party) — a group of PCs that share XP and assist
  each other in combat.

  Stored in an ETS table keyed by party_id. Leader is the first
  member; subsequent members join via `join/2`.

  For simplicity this is a GenServer-free module — all reads and
  writes go through ETS in a single transaction.
  """

  use GenServer

  @table :l1j_parties
  # Counter for party IDs.
  @counter :l1j_party_counter

  # ----- API -----

  def start_link(_opts \\ []) do
    GenServer.start_link(__MODULE__, :ok, name: __MODULE__)
  end

  @doc "Create a new party led by `leader_id`."
  def create(leader_id) do
    # warm up
    :ets.insert_new(@counter, {:counter, next_id()})
    party_id = new_id()

    :ets.insert(
      @table,
      {party_id, %{id: party_id, leader: leader_id, members: MapSet.new([leader_id])}}
    )

    # reverse lookup
    :ets.insert(@table, {leader_id, party_id})
    {:ok, party_id}
  end

  @doc "Join a party. Returns {:ok, party} or {:error, reason}."
  def join(party_id, member_id) do
    case :ets.lookup(@table, party_id) do
      [] ->
        {:error, :no_such_party}

      [{_, party} | _] ->
        members = MapSet.put(party.members, member_id)
        party = %{party | members: members}
        :ets.insert(@table, {party_id, party})
        :ets.insert(@table, {member_id, party_id})
        {:ok, party}
    end
  end

  @doc "Leave whatever party the member is in."
  def leave(member_id) do
    case party_for(member_id) do
      {:ok, party_id, party} ->
        new_members = MapSet.delete(party.members, member_id)

        cond do
          MapSet.size(new_members) == 0 ->
            :ets.delete(@table, party_id)

          member_id == party.leader ->
            # Pass leadership to the next member.
            [new_leader | _] = Enum.to_list(new_members)

            party = %{party | leader: new_leader, members: new_members}
            :ets.insert(@table, {party_id, party})

          true ->
            party = %{party | members: new_members}
            :ets.insert(@table, {party_id, party})
        end

        :ets.delete(@table, member_id)
        :ok

      :none ->
        {:error, :not_in_party}
    end
  end

  @doc "Get the party that this member belongs to (or :none)."
  def party_for(member_id) do
    case :ets.lookup(@table, member_id) do
      [] ->
        :none

      [{_, party_id} | _] ->
        case :ets.lookup(@table, party_id) do
          [] -> :none
          [{_, party} | _] -> {:ok, party_id, party}
        end
    end
  end

  @doc "List members (excluding self) for combat XP distribution."
  def other_members(member_id) do
    case party_for(member_id) do
      {:ok, _, party} ->
        party.members |> MapSet.delete(member_id) |> Enum.to_list()

      :none ->
        []
    end
  end

  # ----- GenServer (counter only) -----

  @impl true
  def init(:ok) do
    :ets.new(@table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@counter, [:set, :named_table, :public])
    :ets.insert(@counter, {:counter, 0})
    {:ok, %{}}
  end

  @impl true
  def handle_call(:next_id, _from, _state) do
    {_, counter} = hd(:ets.lookup(@counter, :counter))
    :ets.insert(@counter, {:counter, counter + 1})
    {:reply, counter + 1, %{}}
  end

  defp new_id do
    GenServer.call(__MODULE__, :next_id)
  end

  defp next_id, do: new_id()
end
