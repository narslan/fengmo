defmodule FengmoWeb.SwatchesLive do
  use FengmoWeb, :live_view

  alias Fengmo.SwatchBadge
  alias FengmoWeb.StudioComponents

  @swatches_history_key "fengmo_swatches_history"
  @max_history 5

  @impl true
  def mount(_params, _session, socket) do
    palette_index = BlendendPalette.index()
    sources = Map.keys(palette_index) |> Enum.sort()
    default_source = List.first(sources)
    default_names = Map.get(palette_index, default_source, [])
    default_name = List.first(default_names)

    active_palette =
      case BlendendPalette.fetch(default_source, default_name) do
        {:ok, palette} -> palette
        _ -> nil
      end

    initial_history =
      if active_palette, do: ["#{default_source}:#{default_name}"], else: []

    socket =
      socket
      |> assign(:code, nil)
      |> assign(:theme, :light)
      |> assign(:form, build_form(default_source, default_name))
      |> assign(:image_base64, nil)
      |> assign(:swatches_history, initial_history)
      |> assign(:swatch_badges, %{})
      |> assign(:history_restored?, false)
      |> assign(:active_canvas_palette, nil)
      |> assign(:error, nil)
      |> assign(
        palette_index: palette_index,
        sources: sources,
        selected_source: default_source,
        available_names: default_names,
        active_palette: active_palette
      )
      |> ensure_badges_rendered(initial_history)

    if connected?(socket) and active_palette do
      send(self(), {:render_swatches, active_palette})
    end

    {:ok, socket}
  end

  @impl true
  def handle_event("change", %{"swatches" => %{"source" => source, "name" => name}}, socket) do
    {selected_source, available_names, selected_name} =
      if source != socket.assigns.selected_source do
        names = Map.get(socket.assigns.palette_index, source, [])
        {source, names, List.first(names)}
      else
        {source, socket.assigns.available_names, name}
      end

    {:noreply, apply_palette_selection(socket, selected_source, available_names, selected_name)}
  end

  @impl true
  def handle_event("select-swatch", %{"swatch" => qualified}, socket) do
    case String.split(qualified, ":", parts: 2) do
      [source, name] ->
        names = Map.get(socket.assigns.palette_index, source, [])
        {:noreply, apply_palette_selection(socket, source, names, name)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("apply-palette", _params, socket) do
    case socket.assigns.active_palette do
      %BlendendPalette{} ->
        qualified = "#{socket.assigns.selected_source}:#{socket.assigns.active_palette.name}"

        {:noreply,
         socket
         |> assign(:active_canvas_palette, qualified)
         |> push_event("set-active-palette", %{palette: qualified})}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("reset-palette", _params, socket) do
    {:noreply,
     socket
     |> assign(:active_canvas_palette, nil)
     |> push_event("set-active-palette", %{palette: nil})}
  end

  @impl true
  def handle_event("palette-changed", %{"palette" => qualified}, socket) do
    socket = assign(socket, :active_canvas_palette, qualified)

    with id when is_binary(id) <- qualified,
         [source, name] <- String.split(id, ":", parts: 2),
         names when names != [] <- Map.get(socket.assigns.palette_index, source),
         true <- name in names do
      {:noreply, apply_palette_selection(socket, source, names, name, record_history?: false)}
    else
      _ -> {:noreply, socket}
    end
  end

  @impl true
  def handle_event(
        "restore-history",
        %{"key" => @swatches_history_key, "history" => saved},
        socket
      )
      when is_list(saved) do
    restore_swatches(socket, saved)
  end

  @impl true
  def handle_event("restore-history", %{"key" => _other_key}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("restore-history", %{"history" => saved}, socket) when is_list(saved) do
    restore_swatches(socket, saved)
  end

  @impl true
  def handle_event("theme-changed", %{"theme" => theme}, socket) do
    theme_atom = if theme == "dark", do: :dark, else: :light

    socket = assign(socket, :theme, theme_atom)

    if socket.assigns.active_palette do
      {image_base64, error} = render_swatches(socket.assigns.active_palette, theme_atom)
      {:noreply, assign(socket, image_base64: image_base64, error: error)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:render_swatches, palette}, socket) do
    {image_base64, error} = render_swatches(palette, socket.assigns.theme)
    {:noreply, assign(socket, image_base64: image_base64, error: error)}
  end

  defp restore_swatches(socket, saved) do
    clean_saved =
      saved
      |> Enum.filter(&(is_binary(&1) and String.contains?(&1, ":")))
      |> Enum.uniq()

    {target_qualified, merged} =
      if is_nil(socket.assigns.active_canvas_palette) and clean_saved != [] do
        [last | _] = clean_saved
        {last, Enum.take(clean_saved, @max_history)}
      else
        current =
          if socket.assigns.active_palette do
            "#{socket.assigns.selected_source}:#{socket.assigns.active_palette.name}"
          else
            ""
          end

        list =
          [current | clean_saved]
          |> Enum.reject(&(&1 == ""))
          |> Enum.uniq()
          |> Enum.take(@max_history)

        {nil, list}
      end

    socket =
      socket
      |> assign(:swatches_history, merged)
      |> assign(:history_restored?, true)
      |> ensure_badges_rendered(merged)
      |> push_event("sync-history", %{key: @swatches_history_key, history: merged})

    socket =
      with qualified when is_binary(qualified) <- target_qualified,
           [source, name] <- String.split(qualified, ":", parts: 2),
           names when names != [] <- Map.get(socket.assigns.palette_index, source),
           true <- name in names do
        apply_palette_selection(socket, source, names, name, record_history?: false)
      else
        _ -> socket
      end

    {:noreply, socket}
  end

  defp apply_palette_selection(socket, source, available_names, name, opts \\ []) do
    record? = Keyword.get(opts, :record_history?, true)

    case BlendendPalette.fetch(source, name) do
      {:ok, palette} ->
        qualified = "#{source}:#{name}"
        {img, err} = render_swatches(palette, socket.assigns.theme)

        socket =
          socket
          |> assign(:form, build_form(source, name))
          |> assign(:image_base64, img)
          |> assign(:error, err)
          |> assign(
            selected_source: source,
            available_names: available_names,
            active_palette: palette
          )
          |> ensure_badges_rendered([qualified])

        if record? do
          StudioComponents.record_swatches_history(socket, qualified)
        else
          socket
        end

      {:error, _} ->
        socket
        |> assign(:form, build_form(source, name))
        |> assign(:image_base64, nil)
        |> assign(:error, "Palette not found")
        |> assign(
          selected_source: source,
          available_names: available_names,
          active_palette: nil
        )
    end
  end

  defp ensure_badges_rendered(socket, qualified_names) do
    existing = socket.assigns.swatch_badges

    updated =
      Enum.reduce(qualified_names, existing, fn qualified, acc ->
        if Map.has_key?(acc, qualified) do
          acc
        else
          case render_badge(qualified) do
            {:ok, b64} -> Map.put(acc, qualified, b64)
            _ -> acc
          end
        end
      end)

    assign(socket, :swatch_badges, updated)
  end

  defp render_badge(qualified) do
    with {:ok, palette} <- BlendendPalette.fetch(qualified),
         {:ok, base64} <- SwatchBadge.render(palette, width: 64, height: 18, radius: 4) do
      {:ok, base64}
    end
  end

  defp build_form(source, name) do
    to_form(%{"source" => source, "name" => name}, as: :swatches)
  end

  defp render_swatches(nil, _theme), do: {nil, nil}

  defp render_swatches(%BlendendPalette{} = palette, theme) do
    case Fengmo.Swatches.render(palette, theme: theme) do
      {:ok, base64} -> {base64, nil}
      {:error, reason} -> {nil, inspect(reason)}
    end
  end
end
