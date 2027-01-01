defmodule FengmoWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use FengmoWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :runtime_footer_image, :string, default: nil
  attr :show_runtime_footer?, :boolean, default: true

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm)"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header id="runtime-footer-sync" phx-hook="RuntimeFooterPref"></header>

    <main class="app-shell">
      {render_slot(@inner_block)}
    </main>

    <footer :if={@show_runtime_footer? and @runtime_footer_image} class="app-shell runtime-footer">
      <div class="card">
        <div class="card-header">
          <span class="hint-text">Live Blend2D Telemetry</span>
          <div class="chip-row">
            <button type="button" phx-click="refresh-runtime-stats" class="glyph-chip is-latin">
              Refresh
            </button>
            <button type="button" phx-click="clear-runtime-stats" class="glyph-chip is-latin">
              Reset
            </button>
          </div>
        </div>
        <div class="canvas-stage" style="min-height: auto;">
          <img
            src={"data:image/png;base64,#{@runtime_footer_image}"}
            alt="Blend2D Runtime Telemetry"
          />
        </div>
      </div>
    </footer>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title="We can't find the internet"
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        Attempting to reconnect
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title="Something went wrong!"
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        Attempting to reconnect
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end
end
