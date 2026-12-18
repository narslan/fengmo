defmodule FengmoWeb.SwatchesLive do
  use FengmoWeb, :live_view

  alias FengmoWeb.StudioComponents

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

    socket =
      socket
      |> assign(:code, nil)
      |> assign(:form, build_form(default_source, default_name))
      |> assign(:image_base64, nil)
      |> assign(:swatches_history, [])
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

    {active_palette, image_base64, error} =
      case BlendendPalette.fetch(selected_source, selected_name) do
        {:ok, palette} ->
          {img, err} = render_swatches(palette)
          {palette, img, err}

        {:error, _} ->
          {nil, nil, "palette not found"}
      end

    {:noreply,
     socket
     |> assign(:form, build_form(selected_source, selected_name))
     |> assign(:image_base64, image_base64)
     |> assign(:error, error)
     |> assign(
       selected_source: selected_source,
       available_names: available_names,
       active_palette: active_palette
     )}
  end

  @impl true
  def handle_info({:render_swatches, palette}, socket) do
    {image_base64, error} = render_swatches(palette)
    {:noreply, assign(socket, image_base64: image_base64, error: error)}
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
