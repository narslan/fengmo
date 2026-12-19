defmodule FengmoWeb.DictionaryLive do
  use FengmoWeb, :live_view
  on_mount FengmoWeb.HistoryHook

  alias Fengmo.Dictionary
  alias FengmoWeb.StudioComponents

  @search_history_key "fengmo_search_history"

  @impl true
  def mount(_params, _session, socket) do
    initial_query = "一"

    socket =
      socket
      |> assign(:code, initial_query)
      |> assign(:has_query_param?, false)
      |> assign(:form, to_form(%{"code" => initial_query}, as: :character_search_form))
      |> assign(:history, [initial_query])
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

        if query != "" do
          socket =
            socket
            |> assign(:has_query_param?, true)
            |> apply_query(query, record_history?: socket.assigns.history_restored?)

          {:noreply, socket}
        else
          {:noreply, assign(socket, :has_query_param?, false)}
        end
    end
  end

  @impl true
  def handle_event("restore-history", %{"history" => saved}, socket) when is_list(saved) do
    clean_saved =
      saved
      |> Enum.filter(&is_binary/1)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == "" or String.contains?(&1, ":")))
      |> Enum.uniq()

    {target_query, merged_history} =
      if not socket.assigns.has_query_param? and clean_saved != [] do
        [last | _] = clean_saved
        {last, Enum.take(clean_saved, 12)}
      else
        current = socket.assigns.code

        merged =
          [current | clean_saved]
          |> Enum.reject(&(&1 == ""))
          |> Enum.uniq()
          |> Enum.take(12)

        {current, merged}
      end

    socket =
      socket
      |> assign(:history, merged_history)
      |> assign(:history_restored?, true)
      |> push_event("sync-history", %{key: @search_history_key, history: merged_history})

    socket =
      if target_query != "" and target_query != socket.assigns.code do
        apply_query(socket, target_query, record_history?: false)
      else
        socket
      end

    {:noreply, socket}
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
      socket = apply_query(socket, glyph, record_history?: true)
      {:noreply, push_patch(socket, to: ~p"/dictionary?#{[q: glyph]}", replace: false)}
    else
      {:noreply, socket}
    end
  end

  defp apply_query(socket, query, opts) do
    record? = Keyword.get(opts, :record_history?, true)

    socket =
      socket
      |> assign(:code, query)
      |> assign(:form, to_form(%{"code" => query}, as: :character_search_form))
      |> load_dictionary_data(query)

    if record? do
      StudioComponents.record_history(socket, query)
    else
      socket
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
