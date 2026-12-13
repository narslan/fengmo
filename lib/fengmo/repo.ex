defmodule Fengmo.Repo do
  use Ecto.Repo,
    otp_app: :fengmo,
    adapter: Ecto.Adapters.SQLite3
end
