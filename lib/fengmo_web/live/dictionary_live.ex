defmodule FengmoWeb.DictionaryLive do
  use FengmoWeb, :live_view
  on_mount FengmoWeb.HistoryHook

  alias Fengmo.Dictionary
  alias FengmoWeb.StudioComponents

  @impl true
  def mount(_params, _session, socket) do
    initial_query = "一"

    socket =
      socket
      |> assign(:active_tab, :dictionary)
      |> assign(:code, initial_query)
      |> assign(:form, to_form(%{"code" => initial_query}, as: :character_search_form))
      |> assign(:history, [initial_query])
      |> assign(:history_restored?, false)
      |> assign(:has_query_param?, false)
      |> load_dictionary_data(initial_query)

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    case Map.get(params, "q") do
      nil ->
        {:noreply, assign(socket, :has_query_param?, false)}

      query ->
        query = String.trim(query)
        socket = assign(socket, :has_query_param?, query != "")

        if query != "" and query != socket.assigns.code do
          socket =
            socket
            |> assign(:code, query)
            |> assign(:form, to_form(%{"code" => query}, as: :character_search_form))
            |> StudioComponents.record_history(query, key: "fengmo_dictionary_history", limit: 5)
            |> load_dictionary_data(query)

          {:noreply, socket}
        else
          {:noreply, socket}
        end
    end
  end

  @impl true
  def handle_event(
        "restore-history",
        %{"key" => "fengmo_dictionary_history", "history" => saved},
        socket
      )
      when is_list(saved) do
    clean_saved =
      saved
      |> Enum.filter(&is_binary/1)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == "" or String.contains?(&1, ":")))
      |> Enum.uniq()
      |> Enum.take(5)

    {target_query, merged} =
      cond do
        socket.assigns.has_query_param? ->
          current = socket.assigns.code
          {current, Enum.take([current | List.delete(clean_saved, current)], 5)}

        clean_saved != [] ->
          {hd(clean_saved), clean_saved}

        true ->
          {socket.assigns.code, [socket.assigns.code]}
      end

    socket =
      socket
      |> assign(:history, merged)
      |> assign(:history_restored?, true)
      |> push_event("sync-history", %{key: "fengmo_dictionary_history", history: merged})

    socket =
      if target_query != "" and target_query != socket.assigns.code do
        socket
        |> assign(:code, target_query)
        |> assign(:form, to_form(%{"code" => target_query}, as: :character_search_form))
        |> load_dictionary_data(target_query)
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_event("restore-history", _params, socket), do: {:noreply, socket}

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
        StudioComponents.record_history(socket, query, key: "fengmo_dictionary_history", limit: 5)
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
        |> StudioComponents.record_history(glyph, key: "fengmo_dictionary_history", limit: 5)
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
    |> assign(:audio_map, %{})
  end

  defp load_dictionary_data(socket, query) do
    entries = Dictionary.search_entries(query, 25)
    compounds = Dictionary.get_compounds_containing(query, 16)

    terms =
      Enum.flat_map(entries, &[&1.simplified, &1.traditional]) ++
        Enum.flat_map(compounds, &[&1.simplified, &1.traditional])

    audio_map = Dictionary.list_audio_for_terms(terms)

    socket
    |> assign(:entries, entries)
    |> assign(:compounds, compounds)
    |> assign(:audio_map, audio_map)
  end
end
