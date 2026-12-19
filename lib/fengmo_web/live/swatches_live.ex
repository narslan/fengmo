defmodule FengmoWeb.SwatchesLive do
  use FengmoWeb, :live_view

  alias FengmoWeb.StudioComponents

  @history_key "fengmo_swatches_history"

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
      |> assign(:saved_palette_id, nil)
      |> assign(:form, build_form(default_source, default_name))
      |> assign(:image_base64, nil)
      |> assign(:swatches_history, initial_history)
      |> assign(:history_restored?, false)
      |> assign(:error, nil)
      |> assign(
        palette_index: palette_index,
        sources: sources,
        selected_source: default_source,
        available_names: default_names,
        active_palette: active_palette
      )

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
  def handle_event("use-as-canvas-palette", _params, socket) do
    case socket.assigns.active_palette do
      %BlendendPalette{source: source, name: name} ->
        qualified = "#{source}:#{name}"

        {:noreply,
         socket
         |> assign(:saved_palette_id, qualified)
         |> put_flash(:info, "Canvas palette set to #{qualified}")
         |> push_event("set-active-palette", %{palette: qualified})}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("reset-canvas-palette", _params, socket) do
    {:noreply,
     socket
     |> assign(:saved_palette_id, nil)
     |> put_flash(:info, "Canvas palette reset to default theme")
     |> push_event("set-active-palette", %{palette: nil})}
  end

  @impl true
  def handle_event("palette-changed", %{"palette" => qualified}, socket) do
    socket = assign(socket, :saved_palette_id, qualified)

    case is_binary(qualified) && String.split(qualified, ":", parts: 2) do
      [source, name] ->
        names = Map.get(socket.assigns.palette_index, source, [])
        {:noreply, apply_palette_selection(socket, source, names, name, record_history?: false)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("restore-history", %{"key" => @history_key, "history" => saved}, socket)
      when is_list(saved) do
    restore_swatches(socket, saved)
  end

  @impl true
  def handle_event("restore-history", %{"history" => saved}, socket) when is_list(saved) do
    restore_swatches(socket, Enum.filter(saved, &String.contains?(&1, ":")))
  end

  @impl true
  def handle_event("clear-swatches-history", _params, socket) do
    kept =
      if socket.assigns.active_palette do
        ["#{socket.assigns.selected_source}:#{socket.assigns.active_palette.name}"]
      else
        []
      end

    {:noreply,
     socket
     |> assign(:swatches_history, kept)
     |> push_event("sync-history", %{key: @history_key, history: kept})}
  end

  @impl true
  def handle_event("theme-changed", %{"theme" => theme}, socket) do
    theme_atom = if theme == "dark", do: :dark, else: :light
    {:noreply, assign(socket, :theme, theme_atom)}
  end

  @impl true
  def handle_info({:render_swatches, palette}, socket) do
    {image_base64, error} = render_swatches(palette)
    {:noreply, assign(socket, image_base64: image_base64, error: error)}
  end

  defp restore_swatches(socket, saved) do
    current =
      if socket.assigns.active_palette do
        "#{socket.assigns.selected_source}:#{socket.assigns.active_palette.name}"
      else
        ""
      end

    merged =
      [current | saved]
      |> Enum.filter(&(is_binary(&1) and String.contains?(&1, ":")))
      |> Enum.uniq()
      |> Enum.take(12)

    {:noreply,
     socket
     |> assign(:swatches_history, merged)
     |> assign(:history_restored?, true)
     |> push_event("sync-history", %{key: @history_key, history: merged})}
  end

  defp apply_palette_selection(socket, source, available_names, name, opts \\ []) do
    record? = Keyword.get(opts, :record_history?, true)

    case BlendendPalette.fetch(source, name) do
      {:ok, palette} ->
        {img, err} = render_swatches(palette)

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

        if record? do
          StudioComponents.record_swatches_history(socket, "#{source}:#{name}")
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

  defp build_form(source, name) do
    to_form(%{"source" => source, "name" => name}, as: :swatches)
  end

  defp render_swatches(nil), do: {nil, nil}

  defp render_swatches(%BlendendPalette{} = palette) do
    case Fengmo.Swatches.render(palette) do
      {:ok, base64} -> {base64, nil}
      {:error, reason} -> {nil, inspect(reason)}
    end
  end
end
