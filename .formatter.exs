[
  inputs: [
    "{mix,.formatter}.exs",
    "config/*.exs",
    "apps/*/{mix,.formatter}.exs",
    "apps/*/lib/**/*.{ex,exs}",
    "apps/*/test/**/*.{ex,exs}"
  ],
  outputs: [".formatter.exs"],
  locals: [
    # common aliases
  ]
]
