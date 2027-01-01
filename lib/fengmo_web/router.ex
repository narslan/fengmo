defmodule FengmoWeb.Router do
  use FengmoWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {FengmoWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", FengmoWeb do
    pipe_through :browser

    get "/", PageController, :home
    live "/character", CharacterLive, :index
    live "/swatches", SwatchesLive, :index
    live "/dictionary", DictionaryLive, :index
    live "/debug/runtime", RuntimeDebugLive
  end

  # Other scopes may use custom stacks.
  # scope "/api", FengmoWeb do
  #   pipe_through :api
  # end
end
