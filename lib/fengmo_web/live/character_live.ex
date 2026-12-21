defmodule FengmoWeb.CharacterLive do
  use FengmoWeb, :live_view
  on_mount FengmoWeb.HistoryHook

  alias Fengmo.Dictionary
  alias Fengmo.Renderer
  alias FengmoWeb.StudioComponents

  @fallback_component_inks [
    {5, 150, 105},
    {215, 38, 56},
    {79, 70, 229},
    {217, 119, 6},
    {124, 58, 237}
  ]

  @impl true
  def mount(_params, _session, socket) do
    initial_glyph = "一"

    socket =
      socket
      |> assign(:active_tab, :character)
      |> assign(:code, initial_glyph)
      |> assign(:form, to_form(%{"code" => initial_glyph}, as: :character_search_form))
      |> assign(:history, [initial_glyph])
      |> assign(:history_restored?, false)
      |> assign(:has_query_param?, false)
      |> assign(:submitted?, false)
      |> assign(:image_base64, nil)
      |> assign(:ancient_scripts, nil)
      |> assign(:stroke_steps, [])
      |> assign(:decomposition_components, [])
      |> assign(:decomposition_tokens, [])
      |> assign(:component_icons, %{})
      |> assign(:audio_entries, [])
      |> assign(:error, nil)
      |> assign(:render_ms, nil)
      |> assign(:render_mode, nil)
      |> assign(:rendering?, false)
      |> assign(:render_ref, nil)
      |> assign(:pending_render_code, nil)
      |> assign(:theme, :light)
      |> assign(:theme_synced?, false)
      |> assign(:active_palette, nil)
      |> load_character_data(initial_glyph)

    socket =
      if connected?(socket) do
        request_render(socket, initial_glyph)
      else
        socket
      end

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    case Map.get(params, "q") do
      nil ->
        {:noreply, assign(socket, :has_query_param?, false)}

      query ->
        glyph = extract_single_han(query)
        socket = assign(socket, :has_query_param?, glyph != "")

        if glyph != "" and glyph != socket.assigns.code do
          socket =
            socket
            |> assign(:code, glyph)
            |> assign(:form, to_form(%{"code" => glyph}, as: :character_search_form))
            |> StudioComponents.record_history(glyph)
            |> load_character_data(glyph)
            |> request_render(glyph)

          {:noreply, socket}
        else
          {:noreply, socket}
        end
    end
  end

  @impl true
  def handle_event(
        "restore-history",
        %{"key" => "fengmo_character_history", "history" => saved},
        socket
      )
      when is_list(saved) do
    clean_saved =
      saved
      |> Enum.filter(&is_binary/1)
      |> Enum.map(&extract_single_han/1)
      |> Enum.reject(&(&1 == ""))
      |> Enum.uniq()
      |> Enum.take(8)

    {target_glyph, merged} =
      cond do
        socket.assigns.has_query_param? ->
          current = socket.assigns.code
          {current, Enum.take([current | List.delete(clean_saved, current)], 8)}

        clean_saved != [] ->
          {hd(clean_saved), clean_saved}

        true ->
          {socket.assigns.code, [socket.assigns.code]}
      end

    socket =
      socket
      |> assign(:history, merged)
      |> assign(:history_restored?, true)
      |> push_event("sync-history", %{key: "fengmo_character_history", history: merged})

    socket =
      if target_glyph != "" and target_glyph != socket.assigns.code do
        socket
        |> assign(:code, target_glyph)
        |> assign(:form, to_form(%{"code" => target_glyph}, as: :character_search_form))
        |> load_character_data(target_glyph)
        |> request_render(target_glyph)
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_event("restore-history", _params, socket), do: {:noreply, socket}

  @impl true
  def handle_event("code-change", %{"character_search_form" => %{"code" => code}}, socket) do
    glyph = extract_single_han(code)

    socket =
      socket
      |> assign(:form, to_form(%{"code" => glyph}, as: :character_search_form))

    if glyph != "" and glyph != socket.assigns.code do
      socket =
        socket
        |> assign(:code, glyph)
        |> StudioComponents.record_history(glyph)
        |> load_character_data(glyph)
        |> request_render(glyph)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("theme-changed", %{"theme" => theme_str}, socket) do
    theme = if theme_str == "dark", do: :dark, else: :light
    was_synced? = socket.assigns.theme_synced?

    {active_palette, palette_updated?} =
      harmonize_palette_for_theme(socket.assigns.active_palette, theme)

    socket =
      socket
      |> assign(:theme, theme)
      |> assign(:theme_synced?, true)
      |> assign(:active_palette, active_palette)
      |> refresh_component_colors()

    socket =
      if palette_updated? and active_palette do
        push_event(socket, "set-active-palette", %{
          palette: "#{active_palette.source}:#{active_palette.name}"
        })
      else
        socket
      end

    cond do
      was_synced? and socket.assigns.theme == theme and not palette_updated? ->
        {:noreply, socket}

      socket.assigns.code == "" ->
        {:noreply, socket}

      true ->
        {:noreply, request_render(socket, socket.assigns.code)}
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

    socket =
      socket
      |> assign(:active_palette, palette)
      |> refresh_component_colors()

    socket =
      if palette_updated? and palette do
        push_event(socket, "set-active-palette", %{
          palette: "#{palette.source}:#{palette.name}"
        })
      else
        socket
      end

    if socket.assigns.code == "" do
      {:noreply, socket}
    else
      {:noreply, request_render(socket, socket.assigns.code)}
    end
  end

  @impl true
  def handle_event("select-glyph", %{"glyph" => raw_glyph}, socket) do
    glyph = extract_single_han(raw_glyph)

    if glyph != "" do
      socket =
        socket
        |> assign(:code, glyph)
        |> assign(:form, to_form(%{"code" => glyph}, as: :character_search_form))
        |> StudioComponents.record_history(glyph)
        |> load_character_data(glyph)
        |> request_render(glyph)

      {:noreply, push_patch(socket, to: ~p"/character?#{[q: glyph]}", replace: false)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("render", _params, socket) do
    code = socket.assigns.code
    target = if code == "", do: "一", else: code
    {:noreply, request_render(socket, target)}
  end

  defp load_character_data(socket, "") do
    socket
    |> assign(:char_info, nil)
    |> assign(:audio_entries, [])
    |> assign(:stroke_steps, [])
    |> assign(:decomposition_components, [])
    |> assign(:decomposition_tokens, [])
    |> assign(:component_icons, %{})
  end

  defp load_character_data(socket, query) do
    char_info = Dictionary.get_character(query)
    components = build_decomposition_components(char_info, socket.assigns[:active_palette])
    tokens = build_decomposition_tokens(char_info, components)
    audio_entries = Dictionary.list_audio_for_term(query)

    socket
    |> assign(:char_info, char_info)
    |> assign(:audio_entries, audio_entries)
    |> assign(:stroke_steps, [])
    |> assign(:decomposition_components, components)
    |> assign(:decomposition_tokens, tokens)
    |> assign(:component_icons, %{})
  end

  defp refresh_component_colors(socket) do
    components =
      build_decomposition_components(socket.assigns[:char_info], socket.assigns[:active_palette])

    tokens = build_decomposition_tokens(socket.assigns[:char_info], components)

    socket
    |> assign(:decomposition_components, components)
    |> assign(:decomposition_tokens, tokens)
  end

  defp build_decomposition_components(char_info, active_palette) do
    swatches = component_ink_swatches(active_palette)
    swatch_count = length(swatches)

    char_info
    |> Dictionary.get_decomposition_components()
    |> Enum.with_index()
    |> Enum.map(fn {comp, idx} ->
      ink = Enum.at(swatches, rem(idx, swatch_count))
      Map.put(comp, :ink_rgb, ink)
    end)
  end

  defp component_ink_swatches(%BlendendPalette{colors: [_ | _] = colors}), do: colors
  defp component_ink_swatches(_), do: @fallback_component_inks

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

  defp build_decomposition_tokens(nil, _components), do: []

  defp build_decomposition_tokens(%{decomposition_pattern: pattern}, components)
       when is_binary(pattern) and pattern != "" do
    comp_map = Map.new(components, &{&1.glyph, &1})

    pattern
    |> String.graphemes()
    |> Enum.map(fn grapheme ->
      %{text: grapheme, component: Map.get(comp_map, grapheme)}
    end)
  end

  defp build_decomposition_tokens(_, _components), do: []

  defp request_render(socket, code) when is_binary(code) do
    if socket.assigns.rendering? do
      assign(socket, :pending_render_code, code)
    else
      start_render_task(socket, code)
    end
  end

  defp start_render_task(socket, code) when is_binary(code) do
    parent = self()
    ref = make_ref()
    char_info = socket.assigns.char_info
    components = socket.assigns.decomposition_components
    render_palette = resolve_render_palette(socket)

    {:ok, _pid} =
      Task.start(fn ->
        start = System.monotonic_time()

        target_char =
          if char_info && char_info.glyph == code do
            char_info
          else
            Dictionary.get_character(code)
          end

        strokes =
          case target_char do
            %{strokes: s} when is_list(s) -> s
            _ -> []
          end

        render_mode =
          if strokes != [] and String.length(String.trim(code)) <= 1 do
            :strokes
          else
            :font
          end

        result =
          try do
            Renderer.render(code, strokes: strokes, palette: render_palette)
          catch
            kind, reason ->
              {:error, Exception.format(kind, reason, __STACKTRACE__)}
          end

        stroke_steps =
          if strokes != [] do
            case Renderer.render_consecutive_strokes(strokes, palette: render_palette) do
              {:ok, steps} -> steps
              _ -> []
            end
          else
            []
          end

        component_icons =
          Map.new(components, fn comp ->
            icon_b64 =
              case Renderer.render_component_icon(comp.glyph, comp.strokes,
                     size: 96,
                     padding: 8,
                     palette: render_palette,
                     ink_color: comp.ink_rgb,
                     stroke_color: comp.ink_rgb
                   ) do
                {:ok, b64} -> b64
                _ -> nil
              end

            {comp.glyph, icon_b64}
          end)

        ancient_scripts =
          try do
            candidates = Dictionary.glyph_candidates(code)
            Renderer.render_ancient_script(candidates, palette: render_palette)
          catch
            kind, reason ->
              {:error, Exception.format(kind, reason, __STACKTRACE__)}
          end

        elapsed_ms =
          System.monotonic_time()
          |> Kernel.-(start)
          |> System.convert_time_unit(:native, :millisecond)

        send(
          parent,
          {:render_complete, ref, result, stroke_steps, component_icons, ancient_scripts,
           render_mode, elapsed_ms}
        )
      end)

    socket
    |> assign(:submitted?, true)
    |> assign(:rendering?, true)
    |> assign(:render_ref, ref)
    |> assign(:render_ms, nil)
    |> assign(:error, nil)
  end

  defp resolve_render_palette(socket) do
    case socket.assigns[:active_palette] do
      %BlendendPalette{} = p -> p
      nil -> socket.assigns.theme
    end
  end

  @impl true
  def handle_info(
        {:render_complete, ref, result, stroke_steps, component_icons, ancient_scripts,
         render_mode, render_ms},
        socket
      ) do
    if socket.assigns.render_ref != ref do
      {:noreply, socket}
    else
      {image_base64, error1} = normalize_render_result(result)
      {ancient_image_base64, error2} = normalize_render_result(ancient_scripts)
      pending_code = socket.assigns.pending_render_code

      socket =
        socket
        |> assign(:submitted?, true)
        |> assign(:image_base64, image_base64)
        |> assign(:ancient_scripts, ancient_image_base64)
        |> assign(:stroke_steps, stroke_steps)
        |> assign(:component_icons, component_icons)
        |> assign(:render_mode, render_mode)
        |> assign(:error, error1 || error2)
        |> assign(:render_ms, render_ms)
        |> assign(:rendering?, false)
        |> assign(:render_ref, nil)
        |> assign(:pending_render_code, nil)

      socket =
        if is_binary(pending_code) do
          request_render(socket, pending_code)
        else
          socket
        end

      {:noreply, socket}
    end
  end

  defp normalize_render_result({:ok, base64}) when is_binary(base64) and base64 != "" do
    {base64, nil}
  end

  defp normalize_render_result({:ok, base64}) when is_binary(base64) do
    {nil, "Renderer returned an empty image."}
  end

  defp normalize_render_result({:error, reason}) do
    message = reason |> to_string() |> String.trim()
    message = if message == "", do: "Unknown render error.", else: message
    {nil, message}
  end

  defp normalize_render_result(other) do
    {nil, "Unexpected render result: #{inspect(other)}"}
  end

  defp extract_single_han(input) when is_binary(input) do
    input
    |> String.graphemes()
    |> Enum.find("", &Regex.match?(~r/\p{Han}/u, &1))
  end
end
