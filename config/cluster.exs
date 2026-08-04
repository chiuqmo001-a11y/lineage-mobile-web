import Config

# Cluster topology for libcluster.
#
# In :dev, no clustering is started — single node, `Cluster.Supervisor`
# starts with an empty topology list and is a no-op.
#
# In :prod, set `CLUSTER_NODES="host1,host2,host3"` and pick a strategy
# (EPMD is the simplest when running as bare Erlang nodes on the same
# network). For Kubernetes, use Cluster.Strategy.Kubernetes instead.
if config_env() == :prod do
  nodes =
    System.get_env("CLUSTER_NODES", "")
    |> String.split(",", trim: true)
    |> Enum.map(&String.to_atom/1)

  config :l1j_core, :cluster_topology,
    topology: [
      game: [
        strategy: Cluster.Strategy.Epmd,
        config: [hosts: nodes],
        connect_timeout: 5_000,
        ping_timeout: 1_000
      ]
    ]
end
