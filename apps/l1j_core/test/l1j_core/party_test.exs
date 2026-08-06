defmodule L1jCore.PartyTest do
  use ExUnit.Case, async: false

  alias L1jCore.Party

  setup do
    case Process.whereis(Party) do
      nil -> {:ok, _} = Party.start_link([])
      _ -> :ok
    end

    :ok
  end

  test "create/1 returns a party_id" do
    assert {:ok, pid1} = Party.create("pc_a")
    assert {:ok, pid2} = Party.create("pc_b")
    assert pid1 != pid2
  end

  test "join/2 adds the member" do
    {:ok, pid} = Party.create("pc_a")
    {:ok, party} = Party.join(pid, "pc_b")

    assert MapSet.member?(party.members, "pc_a")
    assert MapSet.member?(party.members, "pc_b")
    assert MapSet.size(party.members) == 2
  end

  test "leave/1 removes the member and clears the party when empty" do
    {:ok, pid} = Party.create("pc_a")
    :ok = Party.leave("pc_a")

    assert Party.party_for("pc_a") == :none
    assert Party.party_for(pid) == :none
  end

  test "leave/1 of a non-leader keeps the party and a new leader" do
    {:ok, pid} = Party.create("pc_a")
    {:ok, _} = Party.join(pid, "pc_b")
    :ok = Party.leave("pc_b")

    {:ok, _pid2, party} = Party.party_for("pc_a")
    assert party.leader == "pc_a"
    assert MapSet.size(party.members) == 1
  end

  test "leave/1 of the leader passes leadership to the next member" do
    {:ok, pid} = Party.create("pc_a")
    {:ok, _} = Party.join(pid, "pc_b")
    :ok = Party.leave("pc_a")

    {:ok, _pid2, party} = Party.party_for("pc_b")
    assert party.leader == "pc_b"
  end

  test "other_members/1 returns everyone except self" do
    {:ok, pid} = Party.create("pc_a")
    {:ok, _} = Party.join(pid, "pc_b")
    {:ok, _} = Party.join(pid, "pc_c")

    assert Party.other_members("pc_a") |> Enum.sort() == ["pc_b", "pc_c"]
    assert Party.other_members("pc_b") == ["pc_a", "pc_c"]
  end

  test "join/2 errors on unknown party" do
    assert {:error, :no_such_party} = Party.join(:nonexistent_party_xyz, "pc_a")
  end
end
