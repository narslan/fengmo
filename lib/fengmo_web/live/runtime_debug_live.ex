defmodule FengmoWeb.RuntimeDebugLive do
  use FengmoWeb, :live_view

  alias Fengmo.Renderer
  alias Fengmo.Renderer.Telemetry

  @auto_refresh_ms 2_000

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:active_tab, :debug)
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
    <div class="mx-auto max-w-4xl px-4 py-8 space-y-6">
      <div class="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 class="text-xl font-semibold tracking-tight">Blend2D Runtime Telemetry</h1>
          <p class="text-sm opacity-75">
            Live native memory pools, JIT pipeline cache, and recent render timings
            <span :if={@last_updated}>· Updated <%= @last_updated %></span>
          </p>
        </div>

        <div class="flex items-center gap-2">
          <button
            type="button"
            phx-click="refresh"
            class="rounded-md border px-3 py-1.5 text-sm font-medium hover:opacity-80"
          >
            Refresh Now
          </button>

          <button
            type="button"
            phx-click="toggle-auto-refresh"
            class={[
              "rounded-md border px-3 py-1.5 text-sm font-medium",
              @auto_refresh? && "bg-rose-600 text-white border-rose-600"
            ]}
          >
            <%= if @auto_refresh?, do: "Auto-Refresh: ON (2s)", else: "Auto-Refresh: OFF" %>
          </button>
        </div>
      </div>

      <div :if={@error} class="rounded-md border border-rose-500/40 bg-rose-500/10 p-4 text-sm text-rose-600">
        <%= @error %>
      </div>

      <div :if={@stats_image} class="overflow-hidden rounded-lg border shadow-sm">
        <img
          src={"data:image/png;base64,#{@stats_image}"}
          alt="Blend2D Runtime Telemetry Card"
          class="w-full h-auto block"
        />
      </div>
    </div>
    """
  end
end
