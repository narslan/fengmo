defmodule FengmoWeb.RuntimeModalHook do
  @moduledoc """
  LiveView `on_mount` hook that manages the quick-inspect Blend2D runtime
  telemetry modal (`open-runtime-modal`, `refresh-runtime-modal`, `close-runtime-modal`).
  """
  import Phoenix.Component, only: [assign: 3]
  import Phoenix.LiveView, only: [attach_hook: 4]

  alias Fengmo.Renderer
  alias Fengmo.Renderer.Telemetry

  def on_mount(:default, _params, _session, socket) do
    socket =
      socket
      |> assign(:runtime_modal_open?, false)
      |> assign(:runtime_modal_image, nil)
      |> assign(:runtime_modal_error, nil)
      |> attach_hook(:runtime_modal_events, :handle_event, &handle_event/3)

    {:cont, socket}
  end

  defp handle_event("open-runtime-modal", _params, socket) do
    {:halt, socket |> assign(:runtime_modal_open?, true) |> refresh_modal()}
  end

  defp handle_event("refresh-runtime-modal", _params, socket) do
    {:halt, refresh_modal(socket)}
  end

  defp handle_event("close-runtime-modal", _params, socket) do
    {:halt,
     socket
     |> assign(:runtime_modal_open?, false)
     |> assign(:runtime_modal_error, nil)}
  end

  defp handle_event(_event, _params, socket), do: {:cont, socket}

  defp refresh_modal(socket) do
    palette = socket.assigns[:active_palette] || socket.assigns[:theme] || :light
    grouped_stats = Telemetry.grouped_stats(5)

    case Renderer.render_runtime_stats(%{grouped_stats: grouped_stats}, palette: palette) do
      {:ok, base64} ->
        socket
        |> assign(:runtime_modal_image, base64)
        |> assign(:runtime_modal_error, nil)

      {:error, reason} ->
        socket
        |> assign(:runtime_modal_error, to_string(reason))
    end
  end
end
