defmodule FengmoWeb.PageController do
  use FengmoWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
