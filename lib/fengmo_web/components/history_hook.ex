defmodule FengmoWeb.HistoryHook do
  import Phoenix.LiveView
  import Phoenix.Component
  alias FengmoWeb.StudioComponents

  def on_mount(:default, _params, _session, socket) do
    socket =
      socket
      |> assign_new(:history_restored?, fn -> false end)
      |> assign_new(:theme, fn -> :light end)
      |> attach_hook(:history, :handle_event, &handle_history_event/3)
      |> attach_hook(:theme_sync, :handle_event, &handle_theme_event/3)

    {:cont, socket}
  end

  defp handle_theme_event("theme-changed", %{"theme" => theme_str}, socket) do
    theme = if theme_str == "dark", do: :dark, else: :light

    if socket.view == FengmoWeb.CharacterLive do
      # Let CharacterLive's own handle_event("theme-changed", ...) re-trigger rendering
      {:cont, socket}
    else
      {:halt, assign(socket, :theme, theme)}
    end
  end

  defp handle_theme_event(_event, _params, socket), do: {:cont, socket}

  defp handle_history_event("restore-history", %{"history" => saved}, socket)
       when is_list(saved) do
    merged =
      saved
      |> Enum.reverse()
      |> Enum.reduce([], &StudioComponents.push_history(&2, &1))

    current = socket.assigns[:code] || ""

    merged =
      if current != "" and current != "一" do
        StudioComponents.push_history(merged, current)
      else
        if merged == [], do: [current], else: merged
      end

    socket =
      socket
      |> assign(:history, merged)
      |> assign(:history_restored?, true)
      |> push_event("sync-history", %{history: merged})

    {:halt, socket}
  end

  defp handle_history_event("clear-history", _params, socket) do
    active = socket.assigns[:code] || ""
    history = if active != "", do: [active], else: []

    socket =
      socket
      |> assign(:history, history)
      |> push_event("sync-history", %{history: history})

    {:halt, socket}
  end

  defp handle_history_event(_event, _params, socket), do: {:cont, socket}
end
