defmodule FengmoWeb.HistoryHook do
  @moduledoc """
  Shared LiveView lifecycle hook for synchronizing theme changes
  and the active BlendendPalette across studio tabs.
  """
  import Phoenix.Component
  import Phoenix.LiveView

  @custom_history_views [FengmoWeb.CharacterLive, FengmoWeb.DictionaryLive]
  @custom_palette_views [FengmoWeb.CharacterLive, FengmoWeb.DictionaryLive]

  def on_mount(:default, _params, _session, socket) do
    socket =
      socket
      |> assign_new(:history, fn -> [] end)
      |> assign_new(:history_restored?, fn -> false end)
      |> assign_new(:theme, fn -> :light end)
      |> assign_new(:active_palette, fn -> nil end)
      |> attach_hook(:studio_history_events, :handle_event, &handle_studio_event/3)

    {:cont, socket}
  end

  defp handle_studio_event("restore-history", _params, socket) do
    if socket.view in @custom_history_views do
      {:cont, socket}
    else
      {:halt, socket}
    end
  end

  defp handle_studio_event("palette-changed", %{"palette" => qualified}, socket) do
    if socket.view in @custom_palette_views do
      {:cont, socket}
    else
      palette = resolve_palette(qualified)
      {:halt, assign(socket, :active_palette, palette)}
    end
  end

  defp handle_studio_event("theme-changed", %{"theme" => theme_str}, socket) do
    if socket.view in @custom_palette_views do
      {:cont, socket}
    else
      theme = if theme_str == "dark", do: :dark, else: :light
      {:halt, assign(socket, :theme, theme)}
    end
  end

  defp handle_studio_event(_event, _params, socket), do: {:cont, socket}

  defp resolve_palette(id) when is_binary(id) and id != "" do
    case BlendendPalette.fetch(id) do
      {:ok, %BlendendPalette{} = p} -> p
      _ -> nil
    end
  end

  defp resolve_palette(_), do: nil
end
