defmodule FengmoWeb.RuntimeDebugLive do
  use FengmoWeb, :live_view

  alias Fengmo.Renderer
  alias Fengmo.Renderer.Telemetry
  alias FengmoWeb.StudioComponents

  @auto_refresh_ms 2_000

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:active_tab, :debug)
      |> assign(:code, "")
      |> assign(:theme, :light)
      |> assign(:active_palette, nil)
      |> assign(:auto_refresh?, false)
      |> assign(:stats_image, nil)
      |> assign(:error, nil)
      |> assign(:last_updated, nil)

    socket =
      if connected?(socket) do
        refresh_stats(socket)
      else
        socket
      end

    {:ok, socket}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, refresh_stats(socket)}
  end

  @impl true
  def handle_event("clear-history", _params, socket) do
    Telemetry.clear()
    {:noreply, refresh_stats(socket)}
  end

  @impl true
  def handle_event("toggle-auto-refresh", _params, socket) do
    next? = not socket.assigns.auto_refresh?

    if next? do
      Process.send_after(self(), :tick, @auto_refresh_ms)
    end

    {:noreply, assign(socket, :auto_refresh?, next?)}
  end

  @impl true
  def handle_event("theme-changed", %{"theme" => theme_str}, socket) do
    theme = if theme_str == "dark", do: :dark, else: :light
    {:noreply, socket |> assign(:theme, theme) |> refresh_stats()}
  end

  @impl true
  def handle_event("restore-history", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("palette-changed", %{"palette" => qualified}, socket) do
    palette =
      with id when is_binary(id) <- qualified,
           {:ok, %BlendendPalette{} = p} <- BlendendPalette.fetch(id) do
        p
      else
        _ -> nil
      end

    {:noreply, socket |> assign(:active_palette, palette) |> refresh_stats()}
  end

  @impl true
  def handle_info(:tick, socket) do
    if socket.assigns.auto_refresh? do
      Process.send_after(self(), :tick, @auto_refresh_ms)
      {:noreply, refresh_stats(socket)}
    else
      {:noreply, socket}
    end
  end

  defp refresh_stats(socket) do
    palette = socket.assigns.active_palette || socket.assigns.theme
    measurements = Telemetry.recent(8)

    case Renderer.render_runtime_stats(%{measurements: measurements}, palette: palette) do
      {:ok, base64} ->
        socket
        |> assign(:stats_image, base64)
        |> assign(:error, nil)
        |> assign(:last_updated, Calendar.strftime(DateTime.utc_now(), "%H:%M:%S UTC"))

      {:error, reason} ->
        socket
        |> assign(:error, to_string(reason))
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="app-shell">
      <StudioComponents.studio_header active_tab={@active_tab} />

      <section class="card">
        <div class="card-header">
          <div>
            <h2>Blend2D Runtime Telemetry</h2>
            <span :if={@last_updated} class="hint-text">Updated {@last_updated}</span>
          </div>

          <div class="chip-row">
            <button type="button" phx-click="refresh" class="glyph-chip is-latin">
              Refresh
            </button>

            <button type="button" phx-click="clear-history" class="glyph-chip is-latin">
              Clear History
            </button>

            <button
              type="button"
              phx-click="toggle-auto-refresh"
              class="glyph-chip is-latin"
              aria-pressed={to_string(@auto_refresh?)}
            >
              {if @auto_refresh?, do: "Auto-Refresh: ON (2s)", else: "Auto-Refresh: OFF"}
            </button>
          </div>
        </div>

        <div :if={@error} class="alert-error">
          {@error}
        </div>

        <div :if={@stats_image} class="canvas-stage">
          <img
            src={"data:image/png;base64,#{@stats_image}"}
            alt="Blend2D Runtime Telemetry Card"
          />
        </div>
      </section>
    </div>
    """
  end
end
