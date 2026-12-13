defmodule SishengWeb.HistoryHook do
  import Phoenix.LiveView
  import Phoenix.Component
  alias SishengWeb.StudioComponents

  def on_mount(:default, _params, _session, socket) do
    socket =
      socket
      |> assign(:history_restored?, false)
      |> attach_hook(:history_events, :handle_event, &handle_history_event/3)

    {:cont, socket}
  end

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
