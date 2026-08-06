defmodule L1jLive.AccountsController do
  @moduledoc """
  Plain HTTP controller for sign-up / sign-in.

  For now password is stored as plain text (NOT production ready —
  we'll use Argon2 or Bcrypt in a later phase).
  """

  use L1jLive, :controller

  alias L1jPersistence.Accounts.User

  def signup(conn, params) do
    changeset = User.changeset(%User{}, params)

    if changeset.valid? do
      {:ok, _user} = insert_user(changeset)
      redirect(conn, to: "/home_live")
    else
      render(conn, "signup.html", changeset: changeset, page: %{title: "Sign up"})
    end
  end

  def render_signup(conn, _params) do
    changeset = User.changeset(%User{}, %{})
    render(conn, "signup.html", changeset: changeset, page: %{title: "Sign up"})
  end

  # ─── helpers ──────────────────────────────────────────────────────────────

  # Insert goes through Ecto.Repo when Postgres is wired in.
  # Today we don't start the Repo by default, so we keep this a no-op
  # placeholder. The real insertion lives in
  # `L1jPersistence.Accounts` once the database is configured.

  defp insert_user(changeset) do
    {:ok, _} = Ecto.Changeset.apply_changes(changeset)
    {:ok, %{}}
  end
end
