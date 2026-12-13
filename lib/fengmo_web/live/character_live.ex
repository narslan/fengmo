defmodule SishengWeb.CharacterLive do
  use SishengWeb, :live_view
  on_mount SishengWeb.HistoryHook

  alias Sisheng.Dictionary
  alias Sisheng.Renderer
  alias SishengWeb.StudioComponents

  @component_palette [
    %{
      ink_rgb: {5, 150, 105},
      text_class: "text-emerald-700 dark:text-emerald-400",
      badge_class:
        "border-emerald-200 bg-emerald-50/70 text-emerald-700 dark:border-emerald-800/70 dark:bg-emerald-950/50 dark:text-emerald-300",
      card_hover_class: "hover:border-emerald-400 dark:hover:border-emerald-600"
    },
    %{
      ink_rgb: {215, 38, 56},
      text_class: "text-rose-600 dark:text-rose-400",
      badge_class:
        "border-rose-200 bg-rose-50/70 text-rose-700 dark:border-rose-800/70 dark:bg-rose-950/50 dark:text-rose-300",
      card_hover_class: "hover:border-rose-400 dark:hover:border-rose-600"
    },
    %{
      ink_rgb: {79, 70, 229},
      text_class: "text-indigo-600 dark:text-indigo-400",
      badge_class:
        "border-indigo-200 bg-indigo-50/70 text-indigo-700 dark:border-indigo-800/70 dark:bg-indigo-950/50 dark:text-indigo-300",
      card_hover_class: "hover:border-indigo-400 dark:hover:border-indigo-600"
    },
    %{
      ink_rgb: {217, 119, 6},
      text_class: "text-amber-600 dark:text-amber-400",
      badge_class:
        "border-amber-200 bg-amber-50/70 text-amber-700 dark:border-amber-800/70 dark:bg-amber-950/50 dark:text-amber-300",
      card_hover_class: "hover:border-amber-400 dark:hover:border-amber-600"
    },
    %{
      ink_rgb: {124, 58, 237},
      text_class: "text-violet-600 dark:text-violet-400",
      badge_class:
        "border-violet-200 bg-violet-50/70 text-violet-700 dark:border-violet-800/70 dark:bg-violet-950/50 dark:text-violet-300",
      card_hover_class: "hover:border-violet-400 dark:hover:border-violet-600"
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    initial_glyph = "一"

    socket =
      socket
      |> assign(:code, initial_glyph)
      |> assign(:form, to_form(%{"code" => initial_glyph}, as: :character_search_form))
      |> assign(:history, [initial_glyph])
      |> assign(:submitted?, false)
      |> assign(:image_base64, nil)
      |> assign(:ancient_scripts, nil)
      |> assign(:stroke_steps, [])
      |> assign(:decomposition_components, [])
      |> assign(:decomposition_tokens, [])
      |> assign(:component_icons, %{})
      |> assign(:error, nil)
      |> assign(:render_ms, nil)
      |> assign(:render_mode, nil)
      |> assign(:rendering?, false)
      |> assign(:render_ref, nil)
      |> assign(:pending_render_code, nil)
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
        {:noreply, socket}

      query ->
        query = String.trim(query)

        if query != "" and query != socket.assigns.code do
          socket =
            socket
            |> assign(:code, query)
            |> assign(:form, to_form(%{"code" => query}, as: :character_search_form))
            |> StudioComponents.record_history(query)
            |> load_character_data(query)
            |> request_render(query)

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
      |> load_character_data(query)

    socket =
      if query != "" do
        socket
        |> StudioComponents.record_history(query)
        |> request_render(query)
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
    |> assign(:stroke_steps, [])
    |> assign(:decomposition_components, [])
    |> assign(:decomposition_tokens, [])
    |> assign(:component_icons, %{})
  end

  defp load_character_data(socket, query) do
    char_info = Dictionary.get_character(query)
    components = build_decomposition_components(char_info)
    tokens = build_decomposition_tokens(char_info, components)

    socket
    |> assign(:char_info, char_info)
    |> assign(:decomposition_components, components)
    |> assign(:decomposition_tokens, tokens)
    |> assign(:component_icons, %{})
  end

  defp build_decomposition_components(char_info) do
    palette_count = length(@component_palette)

    char_info
    |> Dictionary.get_decomposition_components()
    |> Enum.with_index()
    |> Enum.map(fn {comp, idx} ->
      style = Enum.at(@component_palette, rem(idx, palette_count))
      Map.merge(comp, style)
    end)
  end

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
            Renderer.render(code, strokes: strokes)
          catch
            kind, reason ->
              {:error, Exception.format(kind, reason, __STACKTRACE__)}
          end

        stroke_steps =
          if strokes != [] do
            case Renderer.render_consecutive_strokes(strokes) do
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
                     ink_color: comp.ink_rgb
                   ) do
                {:ok, b64} -> b64
                _ -> nil
              end

            {comp.glyph, icon_b64}
          end)

        ancient_scripts =
          try do
            Renderer.render_ancient_script(code)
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
end
