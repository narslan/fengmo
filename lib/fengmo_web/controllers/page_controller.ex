defmodule FengmoWeb.PageController do
  use FengmoWeb, :controller

  def home(conn, _params) do
    redirect(conn, to: ~p"/character")
  end
end
