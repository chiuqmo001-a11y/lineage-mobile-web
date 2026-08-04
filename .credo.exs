# Credo configuration — used by `mix credo`.
%{
  configs: [
    %{
      name: "default",
      files: %{
        included: ["lib/", "test/", "apps/"],
        excluded: ["deps/", "_build/", "node_modules/"]
      }
    }
  ]
}