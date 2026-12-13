defmodule SishengWeb.DictionaryLive do
  use SishengWeb, :live_view
  on_mount SishengWeb.HistoryHook

  alias Sisheng.Dictionary
  alias SishengWeb.StudioComponents

  @impl true
  def mount(_params, _session, socket) do
    initial_query = "一"

    socket =
      socket
      |> assign(:code, initial_query)
      |> assign(:form, to_form(%{"code" => initial_query}, as: :character_search_form))
      |> assign(:history, [initial_query])
      |> load_dictionary_data(initial_query)

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    case Map.get(params, "q") do
      nil ->
        {:noreply, socket}

      query ->
        query = String.trim(query)

        if query != "" and query != socket.assigns.code do
          socket =
            socket
            |> assign(:code, query)
            |> assign(:form, to_form(%{"code" => query}, as: :character_search_form))
            |> StudioComponents.record_history(query)
            |> load_dictionary_data(query)

          {:noreply, socket}
        else
          {:noreply, socket}
        end
    end
  end

  @impl true
  def handle_event("code-change", %{"character_search_form" => %{"code" => code}}, socket) do
    query = String.trim(code)

    socket =
      socket
      |> assign(:form, to_form(%{"code" => code}, as: :character_search_form))
      |> assign(:code, query)
      |> load_dictionary_data(query)

    socket =
      if query != "" do
        StudioComponents.record_history(socket, query)
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("select-glyph", %{"glyph" => glyph}, socket) do
    glyph = String.trim(glyph)

    if glyph != "" do
      socket =
        socket
        |> assign(:code, glyph)
        |> assign(:form, to_form(%{"code" => glyph}, as: :character_search_form))
        |> StudioComponents.record_history(glyph)
        |> load_dictionary_data(glyph)

      {:noreply, push_patch(socket, to: ~p"/dictionary?#{[q: glyph]}", replace: false)}
    else
      {:noreply, socket}
    end
  end

  defp load_dictionary_data(socket, "") do
    socket
    |> assign(:entries, [])
    |> assign(:compounds, [])
  end

  defp load_dictionary_data(socket, query) do
    entries = Dictionary.search_entries(query, 25)
    compounds = Dictionary.get_compounds_containing(query, 16)

    socket
    |> assign(:entries, entries)
    |> assign(:compounds, compounds)
  end
end
