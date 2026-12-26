defmodule FengmoWeb.DictionaryLive do
  use FengmoWeb, :live_view
  on_mount FengmoWeb.HistoryHook

  alias Fengmo.Dictionary
  alias Fengmo.Renderer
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
      |> assign(:theme, :light)
      |> assign(:theme_synced?, false)
      |> assign(:active_palette, nil)
      |> assign(:entry_cards, %{})
      |> assign(:compound_cards, %{})
      |> assign(:cards_render_ref, nil)
      |> assign(:cards_task_pid, nil)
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
  def handle_event("theme-changed", %{"theme" => theme_str}, socket) do
    theme = if theme_str == "dark", do: :dark, else: :light
    prev_theme = socket.assigns.theme
    was_synced? = socket.assigns.theme_synced?

    {active_palette, palette_updated?} =
      harmonize_palette_for_theme(socket.assigns.active_palette, theme)

    socket =
      socket
      |> assign(:theme, theme)
      |> assign(:theme_synced?, true)
      |> assign(:active_palette, active_palette)

    socket =
      if palette_updated? and active_palette do
        push_event(socket, "set-active-palette", %{
          palette: "#{active_palette.source}:#{active_palette.name}"
        })
      else
        socket
      end

    if was_synced? and prev_theme == theme and not palette_updated? do
      {:noreply, socket}
    else
      {:noreply, schedule_cards_render(socket)}
    end
  end

  @impl true
  def handle_event("palette-changed", %{"palette" => qualified}, socket) do
    fetched =
      with id when is_binary(id) <- qualified,
           {:ok, %BlendendPalette{} = p} <- BlendendPalette.fetch(id) do
        p
      else
        _ -> nil
      end

    {palette, palette_updated?} =
      if socket.assigns.theme_synced? do
        harmonize_palette_for_theme(fetched, socket.assigns.theme)
      else
        {fetched, false}
      end

    socket = assign(socket, :active_palette, palette)

    socket =
      if palette_updated? and palette do
        push_event(socket, "set-active-palette", %{
          palette: "#{palette.source}:#{palette.name}"
        })
      else
        socket
      end

    {:noreply, schedule_cards_render(socket)}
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

  @impl true
  def handle_info({:dictionary_cards_rendered, ref, entry_cards, compound_cards}, socket) do
    if socket.assigns.cards_render_ref == ref do
      {:noreply,
       socket
       |> assign(:entry_cards, entry_cards)
       |> assign(:compound_cards, compound_cards)
       |> assign(:cards_render_ref, nil)
       |> assign(:cards_task_pid, nil)}
    else
      # Stale render from an earlier keystroke or theme change; discard cleanly
      {:noreply, socket}
    end
  end

  defp load_dictionary_data(socket, "") do
    socket
    |> cancel_cards_render()
    |> assign(:entries, [])
    |> assign(:compounds, [])
    |> assign(:audio_map, %{})
    |> assign(:entry_cards, %{})
    |> assign(:compound_cards, %{})
  end

  defp load_dictionary_data(socket, query) do
    entries = Dictionary.search_entries(query, 25)

    compounds =
      if contains_han?(query) do
        Dictionary.get_compounds_containing(query, 16)
      else
        []
      end

    terms =
      Enum.flat_map(entries, &[&1.simplified, &1.traditional]) ++
        Enum.flat_map(compounds, &[&1.simplified, &1.traditional])

    audio_map = Dictionary.list_audio_for_terms(terms)

    socket
    |> assign(:entries, entries)
    |> assign(:compounds, compounds)
    |> assign(:audio_map, audio_map)
    |> schedule_cards_render()
  end

  defp schedule_cards_render(socket) do
    socket = cancel_cards_render(socket)
    entries = socket.assigns.entries
    compounds = socket.assigns.compounds

    cond do
      entries == [] and compounds == [] ->
        socket
        |> assign(:entry_cards, %{})
        |> assign(:compound_cards, %{})

      connected?(socket) ->
        parent = self()
        ref = make_ref()
        render_palette = resolve_render_palette(socket)

        entry_payloads = Enum.map(entries, &extract_card_payload/1)
        compound_payloads = Enum.map(compounds, &extract_card_payload/1)

        {:ok, pid} =
          Task.start(fn ->
            entry_cards =
              Map.new(entry_payloads, fn item ->
                b64 =
                  case Renderer.render_dictionary_entry_card(item, palette: render_palette) do
                    {:ok, data} -> data
                    _ -> nil
                  end

                {item.id, b64}
              end)

            compound_cards =
              Map.new(compound_payloads, fn item ->
                b64 =
                  case Renderer.render_compound_card(item, palette: render_palette) do
                    {:ok, data} -> data
                    _ -> nil
                  end

                {item.id, b64}
              end)

            send(parent, {:dictionary_cards_rendered, ref, entry_cards, compound_cards})
          end)

        socket
        |> assign(:cards_render_ref, ref)
        |> assign(:cards_task_pid, pid)

      true ->
        socket
        |> assign(:entry_cards, %{})
        |> assign(:compound_cards, %{})
    end
  end

  defp extract_card_payload(record) do
    %{
      id: record.id,
      simplified: record.simplified,
      traditional: record.traditional,
      pinyin: record.pinyin,
      pinyin_marked: record.pinyin_marked,
      definitions: record.definitions
    }
  end

  defp cancel_cards_render(socket) do
    if is_pid(socket.assigns[:cards_task_pid]) and
         Process.alive?(socket.assigns[:cards_task_pid]) do
      Process.exit(socket.assigns[:cards_task_pid], :kill)
    end

    socket
    |> assign(:cards_render_ref, nil)
    |> assign(:cards_task_pid, nil)
  end

  defp resolve_render_palette(socket) do
    case socket.assigns[:active_palette] do
      %BlendendPalette{} = p -> p
      nil -> socket.assigns.theme
    end
  end

  defp harmonize_palette_for_theme(%BlendendPalette{} = palette, theme) do
    if BlendendPalette.polarity(palette) == theme do
      {palette, false}
    else
      fallback_id = if theme == :dark, do: "fengmo:ink_stone", else: "fengmo:xuan_paper"

      case BlendendPalette.fetch(fallback_id) do
        {:ok, default_palette} -> {default_palette, true}
        _ -> {nil, true}
      end
    end
  end

  defp harmonize_palette_for_theme(nil, _theme), do: {nil, false}

  defp contains_han?(query) when is_binary(query) do
    Regex.match?(~r/\p{Han}/u, query)
  end
end
