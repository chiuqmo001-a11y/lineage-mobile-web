defmodule L1jLive.AccountsHTML do
  use L1jLive, :html

  embed_templates("accounts_html/*")

  defp changeset_value(changeset, field) do
    Ecto.Changeset.get_field(changeset, field) |> to_string()
  end

  # Ecto.Changeset error format is `{msg, opts}` per field — the
  # 2-tuple itself, not a list of tuples.
  def error_message({msg, _opts}), do: to_string(msg)
  def error_message(msg), do: to_string(msg)
end
