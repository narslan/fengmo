defmodule FengmoWeb.RuntimeFooterHook do
  @moduledoc """
  LiveView `on_mount` hook that renders the dynamic Blend2D telemetry footer
  and syncs visibility preference with client `localStorage`.
  """
  import Phoenix.Component, only: [assign: 3]
  import Phoenix.LiveView, only: [attach_hook: 4, connected?: 1, push_event: 3]

  alias Fengmo.Renderer
  alias Fengmo.Renderer.Telemetry

  def on_mount(:default, _params, _session, socket) do
    socket =
      socket
      |> assign(:show_runtime_footer?, true)
      |> assign(:runtime_footer_image, nil)
      |> assign(:runtime_footer_timer, nil)
      |> attach_hook(:runtime_footer_events, :handle_event, &handle_event/3)
      |> attach_hook(:runtime_footer_info, :handle_info, &handle_info/2)
      |> attach_hook(:runtime_footer_render, :after_render, &after_render/1)

    socket =
      if connected?(socket) do
        update_footer_image(socket)
      else
        socket
      end

    {:cont, socket}
  end

  defp handle_event("sync-runtime-footer-pref", %{"enabled" => enabled}, socket) do
    show? = enabled == true
    socket = assign(socket, :show_runtime_footer?, show?)

    socket =
      if show? do
        update_footer_image(socket)
      else
        assign(socket, :runtime_footer_image, nil)
      end

    {:halt, socket}
  end

  defp handle_event("toggle-runtime-footer", _params, socket) do
    next? = not socket.assigns.show_runtime_footer?

    socket =
      socket
      |> assign(:show_runtime_footer?, next?)
      |> push_event("set-runtime-footer-pref", %{enabled: next?})

    socket =
      if next? do
        update_footer_image(socket)
      else
        assign(socket, :runtime_footer_image, nil)
      end

    {:halt, socket}
  end

  defp handle_event("clear-runtime-stats", _params, socket) do
    Telemetry.clear()
    {:halt, update_footer_image(socket)}
  end

  defp handle_event("refresh-runtime-stats", _params, socket) do
    {:halt, update_footer_image(socket)}
  end

  defp handle_event(_event, _params, socket), do: {:cont, socket}

  defp handle_info(:refresh_runtime_footer, socket) do
    socket =
      socket
      |> assign(:runtime_footer_timer, nil)
      |> update_footer_image()

    {:halt, socket}
  end

  defp handle_info(_msg, socket), do: {:cont, socket}

  defp after_render(socket) do
    if connected?(socket) and socket.assigns.show_runtime_footer? and
         is_nil(socket.assigns.runtime_footer_timer) do
      ref = Process.send_after(self(), :refresh_runtime_footer, 250)
      assign(socket, :runtime_footer_timer, ref)
    else
      socket
    end
  end

  defp update_footer_image(%{assigns: %{show_runtime_footer?: false}} = socket), do: socket

  defp update_footer_image(socket) do
    palette = socket.assigns[:active_palette] || socket.assigns[:theme] || :light

    case Renderer.render_runtime_stats(palette: palette) do
      {:ok, base64} -> assign(socket, :runtime_footer_image, base64)
      _ -> socket
    end
  end
end
