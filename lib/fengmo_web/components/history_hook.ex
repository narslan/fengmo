defmodule FengmoWeb.HistoryHook do
  @moduledoc """
  Shared LiveView lifecycle hook for synchronizing search history, theme changes,
  and the active BlendendPalette across studio tabs.
  """
  import Phoenix.Component
  import Phoenix.LiveView

  @search_history_key "fengmo_search_history"
  @custom_history_views [FengmoWeb.CharacterLive, FengmoWeb.DictionaryLive]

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

  defp handle_studio_event("restore-history", %{"key" => @search_history_key, "history" => saved}, socket)
       when is_list(saved) do
    if socket.view in @custom_history_views do
      {:cont, socket}
    else
      restore_search_history(socket, saved)
    end
  end

  defp handle_studio_event("restore-history", %{"key" => _other_key}, socket) do
    {:halt, socket}
  end

  defp handle_studio_event("restore-history", %{"history" => saved}, socket) when is_list(saved) do
    clean = Enum.reject(saved, &String.contains?(&1, ":"))

    if socket.view in @custom_history_views do
      {:cont, socket}
    else
      restore_search_history(socket, clean)
    end
  end

  defp handle_studio_event("clear-history", _params, socket) do
    current = Map.get(socket.assigns, :code, "")
    kept = if is_binary(current) and String.trim(current) != "", do: [String.trim(current)], else: []

    {:halt,
     socket
     |> assign(:history, kept)
     |> push_event("sync-history", %{key: @search_history_key, history: kept})}
  end

  defp handle_studio_event("palette-changed", %{"palette" => qualified}, socket) do
    if socket.view == FengmoWeb.CharacterLive do
      {:cont, socket}
    else
      palette = resolve_palette(qualified)
      {:halt, assign(socket, :active_palette, palette)}
    end
  end

  defp handle_studio_event("theme-changed", %{"theme" => theme_str}, socket) do
    if socket.view == FengmoWeb.CharacterLive do
      {:cont, socket}
    else
      theme = if theme_str == "dark", do: :dark, else: :light
      {:halt, assign(socket, :theme, theme)}
    end
  end

  defp handle_studio_event(_event, _params, socket), do: {:cont, socket}

  defp restore_search_history(socket, saved) do
    current = Map.get(socket.assigns, :code, "")

    merged =
      [current | saved]
      |> Enum.filter(&is_binary/1)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == "" or String.contains?(&1, ":")))
      |> Enum.uniq()
      |> Enum.take(12)

    {:halt,
     socket
     |> assign(:history, merged)
     |> assign(:history_restored?, true)
     |> push_event("sync-history", %{key: @search_history_key, history: merged})}
  end

  defp resolve_palette(id) when is_binary(id) and id != "" do
    case BlendendPalette.fetch(id) do
      {:ok, %BlendendPalette{} = p} -> p
      _ -> nil
    end
  end

  defp resolve_palette(_), do: nil
end
