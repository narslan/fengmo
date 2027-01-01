defmodule FengmoWeb.SettingsLive do
  use FengmoWeb, :live_view

  alias FengmoWeb.StudioComponents
  alias Fengmo.Renderer

  @swatches_history_key "fengmo_swatches_history"
  @max_history 5
  @curated_source "fengmo"

  @impl true
  def mount(_params, _session, socket) do
    theme = :light
    {available_names, default_name} = load_theme_palettes(theme)

    active_palette =
      case BlendendPalette.fetch(@curated_source, default_name) do
        {:ok, palette} -> palette
        _ -> nil
      end

    initial_history =
      if active_palette, do: ["#{@curated_source}:#{default_name}"], else: []

    socket =
      socket
      |> assign(:code, nil)
      |> assign(:theme, theme)
      |> assign(:theme_synced?, false)
      |> assign(:form, build_form(default_name))
      |> assign(:image_base64, nil)
      |> assign(:swatches_history, initial_history)
      |> assign(:swatch_badges, %{})
      |> assign(:history_restored?, false)
      |> assign(:active_canvas_palette, nil)
      |> assign(:system_info_image, nil)
      |> assign(:error, nil)
      |> assign(
        selected_source: @curated_source,
        available_names: available_names,
        active_palette: active_palette
      )
      |> ensure_badges_rendered(initial_history)

    if connected?(socket) and active_palette do
      send(self(), {:render_swatches, active_palette})
    end

    {:ok, socket}
  end

  @impl true
  @spec handle_event(<<_::48, _::_*8>>, any(), any()) :: {:noreply, any()}
  def handle_event("change", %{"swatches" => %{"name" => name}}, socket) do
    {:noreply, apply_palette_selection(socket, name)}
  end

  @impl true
  def handle_event("select-swatch", %{"swatch" => qualified}, socket) do
    with [@curated_source, name] <- String.split(qualified, ":", parts: 2),
         {:ok, palette} <- BlendendPalette.fetch(@curated_source, name) do
      socket =
        if palette.theme in [:dark, :light] and palette.theme != socket.assigns.theme do
          switch_catalog_theme(socket, palette.theme)
        else
          socket
        end

      {:noreply, apply_palette_selection(socket, name)}
    else
      _ -> {:noreply, socket}
    end
  end

  @impl true
  def handle_event("apply-palette", _params, socket) do
    case socket.assigns.active_palette do
      %BlendendPalette{} ->
        qualified = "#{@curated_source}:#{socket.assigns.active_palette.name}"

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
         [@curated_source, name] <- String.split(id, ":", parts: 2),
         {:ok, palette} <- BlendendPalette.fetch(@curated_source, name) do
      palette_theme = BlendendPalette.polarity(palette)

      cond do
        not socket.assigns.theme_synced? ->
          socket = switch_catalog_theme(socket, palette_theme)
          {:noreply, apply_palette_selection(socket, name, record_history?: false)}

        palette_theme == socket.assigns.theme and name in socket.assigns.available_names ->
          {:noreply, apply_palette_selection(socket, name, record_history?: false)}

        true ->
          {:noreply, socket}
      end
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
    first_sync? = not socket.assigns.theme_synced?
    theme_changed? = socket.assigns.theme != theme_atom

    socket =
      socket
      |> assign(:theme, theme_atom)
      |> assign(:theme_synced?, true)

    cond do
      not theme_changed? and not first_sync? ->
        {:noreply, socket}

      first_sync? and is_binary(socket.assigns.active_canvas_palette) ->
        # Preserve an already-synced active palette if it matches this theme
        case BlendendPalette.fetch(socket.assigns.active_canvas_palette) do
          {:ok, %{name: name} = palette} ->
            if BlendendPalette.polarity(palette) == theme_atom do
              socket = switch_catalog_theme(socket, theme_atom)
              {:noreply, apply_palette_selection(socket, name, record_history?: false)}
            else
              socket = switch_catalog_theme(socket, theme_atom)
              {_names, default_name} = load_theme_palettes(theme_atom)
              {:noreply, apply_palette_selection(socket, default_name, record_history?: false)}
            end

          _ ->
            socket = switch_catalog_theme(socket, theme_atom)
            {_names, default_name} = load_theme_palettes(theme_atom)
            {:noreply, apply_palette_selection(socket, default_name, record_history?: false)}
        end

      true ->
        socket = switch_catalog_theme(socket, theme_atom)
        {_names, default_name} = load_theme_palettes(theme_atom)
        {:noreply, apply_palette_selection(socket, default_name, record_history?: false)}
    end
  end

  @impl true
  def handle_info({:render_swatches, palette}, socket) do
    {image_base64, error} = render_swatches(palette)
    {:noreply, assign(socket, image_base64: image_base64, error: error)}
  end

  defp switch_catalog_theme(socket, theme) do
    {available_names, _default_name} = load_theme_palettes(theme)

    socket
    |> assign(:theme, theme)
    |> assign(:available_names, available_names)
  end

  defp load_theme_palettes(theme) do
    names =
      theme
      |> BlendendPalette.list_by_theme(@curated_source)
      |> Enum.map(& &1.name)

    preferred_name = if theme == :dark, do: "ink_stone", else: "xuan_paper"

    default_name =
      if preferred_name in names do
        preferred_name
      else
        List.first(names)
      end

    {names, default_name}
  end

  defp restore_swatches(socket, saved) do
    clean_saved =
      saved
      |> Enum.filter(&(is_binary(&1) and String.starts_with?(&1, "#{@curated_source}:")))
      |> Enum.uniq()

    matching_last =
      Enum.find(clean_saved, fn qualified ->
        case BlendendPalette.fetch(qualified) do
          {:ok, %{theme: theme}} -> theme == socket.assigns.theme
          _ -> false
        end
      end)

    merged =
      if clean_saved != [] do
        Enum.take(clean_saved, @max_history)
      else
        if socket.assigns.active_palette do
          ["#{@curated_source}:#{socket.assigns.active_palette.name}"]
        else
          []
        end
      end

    socket =
      socket
      |> assign(:swatches_history, merged)
      |> assign(:history_restored?, true)
      |> ensure_badges_rendered(merged)
      |> push_event("sync-history", %{key: @swatches_history_key, history: merged})

    socket =
      with nil <- socket.assigns.active_canvas_palette,
           qualified when is_binary(qualified) <- matching_last,
           [@curated_source, name] <- String.split(qualified, ":", parts: 2),
           true <- name in socket.assigns.available_names do
        apply_palette_selection(socket, name, record_history?: false)
      else
        _ -> socket
      end

    {:noreply, socket}
  end

  defp apply_palette_selection(socket, name, opts \\ []) do
    record? = Keyword.get(opts, :record_history?, true)

    case BlendendPalette.fetch(@curated_source, name) do
      {:ok, palette} ->
        qualified = "#{@curated_source}:#{name}"
        {img, err} = render_swatches(palette)

        system_info_image =
          case Fengmo.Renderer.render_runtime_system_info(palette: palette) do
            {:ok, b64} -> b64
            _ -> nil
          end

        socket =
          socket
          |> assign(:form, build_form(name))
          |> assign(:image_base64, img)
          |> assign(:system_info_image, system_info_image)
          |> assign(:error, err)
          |> assign(:active_palette, palette)
          |> ensure_badges_rendered([qualified])

        if record? do
          StudioComponents.record_swatches_history(socket, qualified)
        else
          socket
        end

      {:error, _} ->
        socket
        |> assign(:form, build_form(name))
        |> assign(:image_base64, nil)
        |> assign(:system_info_image, nil)
        |> assign(:error, "Palette not found")
        |> assign(:active_palette, nil)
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
         {:ok, base64} <- Renderer.render_swatch_badge(palette, width: 64, height: 18, radius: 4) do
      {:ok, base64}
    end
  end

  defp render_swatches(nil), do: {nil, nil}

  defp render_swatches(%BlendendPalette{} = palette) do
    case Renderer.render_palette_preview(palette) do
      {:ok, base64} -> {base64, nil}
      {:error, reason} -> {nil, inspect(reason)}
    end
  end

  defp build_form(name) do
    to_form(%{"name" => name}, as: :swatches)
  end
end
