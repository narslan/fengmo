defmodule Fengmo.Renderer do
  use Blendend.Draw
  alias Blendend.Path
  alias Fengmo.BlendendText

  @moduledoc """
  Evaluates Blendend.Draw code and returns base64-encoded PNG output.
  Provides character rendering via typography and vector stroke path construction,
  backed by `BlendendPalette` (`fengmo:xuan_paper` and `fengmo:ink_stone` by default).
  """

  @fallback_light %{
    bg: {250, 248, 245},
    grid: {235, 220, 210},
    border: {210, 180, 170},
    divider: {236, 226, 216},
    ink: {45, 55, 72},
    stroke: {45, 55, 72},
    muted: {100, 116, 139},
    active: {215, 38, 56}
  }

  @fallback_dark %{
    bg: {38, 35, 32},
    grid: {63, 58, 53},
    border: {87, 80, 73},
    divider: {56, 51, 46},
    ink: {245, 243, 239},
    stroke: {245, 243, 239},
    muted: {168, 162, 158},
    active: {239, 68, 68}
  }

  defp theme_palette(%BlendendPalette{} = bp) do
    polarity = BlendendPalette.polarity(bp)
    defaults = if polarity == :dark, do: @fallback_dark, else: @fallback_light
    colors = bp.colors || []

    stroke = bp.stroke || bp.ink || Enum.at(colors, 0) || defaults.stroke
    ink = bp.ink || bp.stroke || Enum.at(colors, 0) || defaults.ink
    bg = bp.background || defaults.bg
    border = bp.border || bp.stroke || defaults.border
    grid = bp.grid || defaults.grid
    active = Enum.at(colors, 1) || Enum.at(colors, 0) || defaults.active
    divider = bp.grid || defaults.divider
    muted = defaults.muted

    %{
      bg: bg,
      grid: grid,
      border: border,
      divider: divider,
      ink: ink,
      stroke: stroke,
      muted: muted,
      active: active
    }
  end

  defp theme_palette(:dark) do
    case BlendendPalette.fetch("fengmo", "ink_stone") do
      {:ok, %BlendendPalette{} = bp} -> theme_palette(bp)
      _ -> @fallback_dark
    end
  end

  defp theme_palette(_light) do
    case BlendendPalette.fetch("fengmo", "xuan_paper") do
      {:ok, %BlendendPalette{} = bp} -> theme_palette(bp)
      _ -> @fallback_light
    end
  end

  @doc """
  Renders text or character strokes onto a 700×700 Tianzige (田字格) canvas.

  Options:
    * `:strokes` - list of SVG path strings (`[svg_path, ...]`)
    * `:palette` - a `%BlendendPalette{}` struct or `:light` / `:dark`
    * `:theme` - `:light` (default) or `:dark` (used when `:palette` is omitted)
    * `:size` - canvas size in px (default `700`)
    * `:padding` - inner margin in px (default `28`)
  """
  def render(code, opts \\ []) when is_binary(code) do
    trimmed = String.trim(code)
    strokes = Keyword.get(opts, :strokes, [])

    if is_list(strokes) and strokes != [] and String.length(trimmed) <= 1 do
      stroke_opts =
        opts
        |> Keyword.put_new(:size, 700)
        |> Keyword.put_new(:padding, 28)

      render_strokes(strokes, stroke_opts)
    else
      render_text(trimmed, opts)
    end
  end

  defp render_text(trimmed, opts) do
    size = 700
    padding = 28
    len = String.length(trimmed)
    colors = resolve_colors(opts)
    {font_size, x, y} = text_layout(len)

    safe_draw(fn ->
      fonts = BlendendText.font_pair(font_size, latin_style: "Regular")
      draw_x = calculate_draw_x(len, x, padding, size, fonts, trimmed)

      draw size, size do
        clear(fill: colors.bg)
        draw_tianzige_grid(size, padding, colors)
        BlendendText.draw_text(fonts, draw_x, y, trimmed, fill: colors.ink)
      end
      |> handle_draw_result()
    end)
  end

  defp text_layout(len) when len <= 1, do: {400, 150, 520}
  defp text_layout(2), do: {230, 120, 440}
  defp text_layout(3), do: {160, 110, 410}
  defp text_layout(_), do: {110, 110, 390}

  defp calculate_draw_x(1, x, _padding, _size, _fonts, _trimmed), do: x

  defp calculate_draw_x(_len, _x, padding, size, fonts, trimmed) do
    max(padding + 12.0, (size - BlendendText.measure_width(fonts, trimmed)) / 2.0)
  end

  @doc """
  Renders a multi-syllabic Chinese phrase horizontally with tone-marked pinyin
  centered above each character, allowing adjustable character size and color.
  """
  @spec render_phrase([map() | String.t()], keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render_phrase(syllables, opts \\ [])

  def render_phrase([], _opts), do: {:error, "No phrase syllables provided"}

  def render_phrase(syllables, opts) when is_list(syllables) do
    normalized = Enum.map(syllables, &normalize_syllable/1)
    base_palette = resolve_base_palette(opts)
    colors = opts |> Keyword.put_new(:divider_color, base_palette.grid) |> resolve_colors()

    char_size = opts |> Keyword.get(:char_size, 88) |> max(44) |> min(140)
    show_pinyin = Keyword.get(opts, :show_pinyin, true)
    color_opt = Keyword.get(opts, :color, base_palette.ink)
    muted_pinyin_color = colors.muted

    pinyin_size = max(round(char_size * 0.28), 16)
    max_per_row = 6
    count = length(normalized)
    cols = min(count, max_per_row)
    rows = div(count + max_per_row - 1, max_per_row)

    safe_draw(fn ->
      char_fonts = BlendendText.font_pair(char_size, latin_style: "Regular")
      pinyin_fonts = BlendendText.font_pair(pinyin_size, latin_style: "Regular")

      max_pinyin_w =
        if show_pinyin do
          normalized
          |> Enum.map(&BlendendText.measure_width(pinyin_fonts, &1.pinyin))
          |> Enum.max(fn -> 0.0 end)
        else
          0.0
        end

      cell_w = max(round(char_size * 1.38), ceil(max_pinyin_w) + 24)
      pinyin_band_h = if show_pinyin, do: round(pinyin_size * 1.65), else: 0
      char_band_h = round(char_size * 1.24)
      cell_h = pinyin_band_h + char_band_h
      pad_x = 36
      pad_y = 26
      row_gap = 12

      width = max(round(cols * cell_w + pad_x * 2), 420)
      height = max(round(rows * cell_h + max(rows - 1, 0) * row_gap + pad_y * 2), 180)

      draw width, height do
        clear(fill: colors.bg)
        rect(2, 2, width - 4, height - 4, stroke: colors.border, stroke_width: 2, fill: nil)

        Enum.each(Enum.with_index(normalized), fn {syl, idx} ->
          col = rem(idx, cols)
          row = div(idx, cols)

          cell_left = pad_x + col * cell_w
          cell_top = pad_y + row * (cell_h + row_gap)
          cx = cell_left + cell_w / 2.0

          {char_col, py_col} = phrase_syllable_colors(color_opt, syl.tone, muted_pinyin_color)

          if show_pinyin and syl.pinyin != "" do
            py_w = BlendendText.measure_width(pinyin_fonts, syl.pinyin)
            py_y = cell_top + pinyin_size + 2
            guide_y = cell_top + pinyin_band_h - 4

            BlendendText.draw_text(pinyin_fonts, cx - py_w / 2.0, py_y, syl.pinyin, fill: py_col)

            line(cell_left + 10, guide_y, cell_left + cell_w - 10, guide_y,
              stroke: colors.divider,
              stroke_width: 1
            )
          end

          han_w = BlendendText.measure_width(char_fonts, syl.glyph)
          han_y = cell_top + pinyin_band_h + round(char_size * 0.94)
          BlendendText.draw_text(char_fonts, cx - han_w / 2.0, han_y, syl.glyph, fill: char_col)
        end)
      end
      |> handle_draw_result()
    end)
  end

  defp normalize_syllable(%{glyph: g} = s),
    do: %{glyph: g, pinyin: Map.get(s, :pinyin) || "", tone: Map.get(s, :tone)}

  defp normalize_syllable(g) when is_binary(g),
    do: %{glyph: g, pinyin: "", tone: nil}

  @doc """
  Builds a `Blendend.Path` struct from a MakeMeHanzi SVG stroke string.
  Scales coordinates and applies Y-axis flipping from font baseline (900.0 - y).
  """
  @spec build_stroke_path(String.t(), number(), number()) :: Blendend.Path.t()
  def build_stroke_path(stroke, size, padding \\ 12) when is_binary(stroke) do
    drawable = size - 2 * padding
    scale = drawable / 1024.0

    tx = fn x -> padding + x * scale end
    ty = fn y -> padding + (900.0 - y) * scale end

    stroke
    |> String.split(~r/[,\s]+/, trim: true)
    |> parse_stroke_tokens(Path.new!(), tx, ty)
  end

  defp parse_stroke_tokens([], path, _tx, _ty), do: path

  defp parse_stroke_tokens(["M", x, y | rest], path, tx, ty) do
    Path.move_to!(path, tx.(parse_num(x)), ty.(parse_num(y)))
    parse_stroke_tokens(rest, path, tx, ty)
  end

  defp parse_stroke_tokens(["L", x, y | rest], path, tx, ty) do
    Path.line_to!(path, tx.(parse_num(x)), ty.(parse_num(y)))
    parse_stroke_tokens(rest, path, tx, ty)
  end

  defp parse_stroke_tokens(["Q", x1, y1, x2, y2 | rest], path, tx, ty) do
    Path.quad_to!(
      path,
      tx.(parse_num(x1)),
      ty.(parse_num(y1)),
      tx.(parse_num(x2)),
      ty.(parse_num(y2))
    )

    parse_stroke_tokens(rest, path, tx, ty)
  end

  defp parse_stroke_tokens(["C", x1, y1, x2, y2, x3, y3 | rest], path, tx, ty) do
    Path.cubic_to!(
      path,
      tx.(parse_num(x1)),
      ty.(parse_num(y1)),
      tx.(parse_num(x2)),
      ty.(parse_num(y2)),
      tx.(parse_num(x3)),
      ty.(parse_num(y3))
    )

    parse_stroke_tokens(rest, path, tx, ty)
  end

  defp parse_stroke_tokens(["Z" | rest], path, tx, ty) do
    Path.close!(path)
    parse_stroke_tokens(rest, path, tx, ty)
  end

  defp parse_stroke_tokens([_ | rest], path, tx, ty) do
    parse_stroke_tokens(rest, path, tx, ty)
  end

  defp parse_num(binary) when is_binary(binary) do
    case Float.parse(binary) do
      {f, _} -> f
      :error -> 0.0
    end
  end

  defp parse_num(num) when is_number(num), do: num * 1.0

  @doc """
  Renders consecutive cumulative stroke order steps for a character.
  Returns `{:ok, [%{step: 1, total: N, image_base64: "..."}]}` or `{:error, reason}`.
  """
  @spec render_consecutive_strokes([String.t()], keyword()) ::
          {:ok, [map()]} | {:error, String.t()}
  def render_consecutive_strokes(strokes, opts \\ [])

  def render_consecutive_strokes([], _opts), do: {:ok, []}

  def render_consecutive_strokes(strokes, opts) when is_list(strokes) do
    size = Keyword.get(opts, :size, 140)
    padding = Keyword.get(opts, :padding, 12)
    colors = resolve_colors(opts)
    total = length(strokes)

    safe_draw(fn ->
      paths = Enum.map(strokes, &build_stroke_path(&1, size, padding))

      1..total
      |> Enum.reduce_while({:ok, []}, fn step, {:ok, acc} ->
        result =
          draw size, size do
            clear(fill: colors.bg)
            draw_tianzige_grid(size, padding, colors)

            Enum.each(Enum.take(paths, step - 1), &fill_path(&1, fill: colors.stroke))
            fill_path(Enum.at(paths, step - 1), fill: colors.active)
          end

        case result do
          {:ok, base64} ->
            {:cont, {:ok, [%{step: step, total: total, image_base64: base64} | acc]}}

          {:error, reason} ->
            {:halt, {:error, "Step #{step} render failed: #{format_reason(reason)}"}}
        end
      end)
      |> case do
        {:ok, steps} -> {:ok, Enum.reverse(steps)}
        error -> error
      end
    end)
  end

  @doc """
  Renders all strokes of a character together on a single canvas.
  """
  @spec render_strokes([String.t()], keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render_strokes(strokes, opts \\ [])

  def render_strokes([], _opts), do: {:error, "No strokes provided"}

  def render_strokes(strokes, opts) when is_list(strokes) do
    size = Keyword.get(opts, :size, 700)
    padding = Keyword.get(opts, :padding, 28)
    colors = resolve_colors(opts)

    safe_draw(fn ->
      paths = Enum.map(strokes, &build_stroke_path(&1, size, padding))

      draw size, size do
        clear(fill: colors.bg)
        draw_tianzige_grid(size, padding, colors)
        Enum.each(paths, &fill_path(&1, fill: colors.stroke))
      end
      |> handle_draw_result()
    end)
  end

  defp phrase_syllable_colors(color_opt, _tone, muted_pinyin_color) do
    {resolve_color(color_opt), muted_pinyin_color}
  end

  @doc """
  Renders a compact Blend2D Tianzige icon for a decomposition component or radical.
  Prefers SVG stroke paths from the database `strokes` column; falls back to glyph typography
  when stroke paths are unavailable.
  """
  @spec render_component_icon(String.t(), [String.t()], keyword()) ::
          {:ok, String.t()} | {:error, String.t()}
  def render_component_icon(glyph, strokes, opts \\ []) when is_binary(glyph) do
    size = Keyword.get(opts, :size, 96)
    padding = Keyword.get(opts, :padding, 8)
    colors = resolve_colors(opts)

    if is_list(strokes) and strokes != [] do
      render_strokes(strokes,
        size: size,
        padding: padding,
        grid_color: colors.grid,
        border_color: colors.border,
        bg_color: colors.bg,
        stroke_color: colors.stroke
      )
    else
      safe_draw(fn ->
        fonts = BlendendText.font_pair(round(size * 0.6))

        draw size, size do
          clear(fill: colors.bg)
          draw_tianzige_grid(size, padding, colors)

          BlendendText.draw_text(fonts, round(size * 0.2), round(size * 0.73), glyph,
            fill: colors.ink
          )
        end
        |> handle_draw_result()
      end)
    end
  end

  @doc """
  Renders Oracle Bone (甲骨文), Bronze (金文), and Seal (小篆) forms side by side.
  Accepts a single glyph string or a prioritized list of candidate glyphs (e.g.,
  `[simplified, traditional]`), falling back cleanly to `"—"` when unsupported.
  """
  @spec render_ancient_script(String.t() | [String.t()], keyword()) ::
          {:ok, String.t()} | {:error, String.t()}
  def render_ancient_script(glyph_or_candidates, opts \\ [])

  def render_ancient_script(glyph, opts) when is_binary(glyph) do
    render_ancient_script([glyph], opts)
  end

  def render_ancient_script(candidates, opts) when is_list(candidates) do
    candidates =
      candidates
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))
      |> Enum.uniq()

    if candidates == [] do
      {:error, "No glyph provided"}
    else
      cell_size = Keyword.get(opts, :cell_size, 170)
      label_band = 34
      width = cell_size * 3
      height = cell_size + label_band
      colors = resolve_colors(opts)

      scripts = [
        {:oracle, "甲骨文 · Oracle"},
        {:bronze, "金文 · Bronze"},
        {:seal, "小篆 · Seal"}
      ]

      safe_draw(fn ->
        ancient_fonts = BlendendText.fonts_ancient(round(cell_size * 0.56))
        label_fonts = BlendendText.font_pair(14, latin_style: "Regular")
        fallback_fonts = BlendendText.font_pair(round(cell_size * 0.32), latin_style: "Regular")

        draw width, height do
          clear(fill: colors.bg)

          Enum.each(Enum.with_index(scripts), fn {{key, label}, idx} ->
            left = idx * cell_size
            cx = left + cell_size / 2.0

            if idx > 0 do
              line(left, 14, left, height - 14, stroke: colors.divider, stroke_width: 1)
            end

            %{font: font, face: face} = Map.fetch!(ancient_fonts, key)

            case Enum.find(candidates, &Blendend.Text.Face.has_glyph?(face, &1)) do
              nil ->
                dash = "—"
                dash_w = BlendendText.measure_width(fallback_fonts, dash)
                dash_y = round(cell_size * 0.64)

                BlendendText.draw_text(
                  fallback_fonts,
                  cx - dash_w / 2.0,
                  dash_y,
                  dash,
                  fill: colors.muted
                )

              matched_glyph ->
                glyph_w =
                  case Blendend.Text.metrics(font, matched_glyph) do
                    {:ok, %{"advance_x" => adv}} when adv > 0 -> adv
                    _ -> cell_size * 0.56
                  end

                glyph_x = cx - glyph_w / 2.0
                glyph_y = round(cell_size * 0.72)
                text(font, glyph_x, glyph_y, matched_glyph, fill: colors.ink)
            end

            label_w = BlendendText.measure_width(label_fonts, label)
            label_y = cell_size + 20

            BlendendText.draw_text(
              label_fonts,
              cx - label_w / 2.0,
              label_y,
              label,
              fill: colors.muted
            )
          end)
        end
        |> handle_draw_result()
      end)
    end
  end

  # --- Private Helpers ---

  defp safe_draw(fun) do
    try do
      fun.()
    catch
      kind, reason -> {:error, format_failure(kind, reason, __STACKTRACE__)}
    end
  end

  defp resolve_base_palette(opts) do
    case Keyword.get(opts, :palette) do
      %BlendendPalette{} = bp -> theme_palette(bp)
      theme when theme in [:dark, :light] -> theme_palette(theme)
      _ -> theme_palette(Keyword.get(opts, :theme, :light))
    end
  end

  defp resolve_colors(opts) do
    palette = resolve_base_palette(opts)

    Map.new(palette, fn {key, default_val} ->
      color = opts |> Keyword.get(:"#{key}_color", default_val) |> resolve_color()
      {key, color}
    end)
  end

  defp handle_draw_result({:ok, base64}) when is_binary(base64), do: {:ok, base64}
  defp handle_draw_result({:error, reason}), do: {:error, format_reason(reason)}
  defp handle_draw_result(other), do: {:error, "unexpected result: #{inspect(other)}"}

  defp grid_stroke_widths(size) when size <= 200, do: {1.5, 1, 0.5}
  defp grid_stroke_widths(_size), do: {3, 2, 1}

  defp resolve_color("#" <> <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>>) do
    with {ri, ""} <- Integer.parse(r, 16),
         {gi, ""} <- Integer.parse(g, 16),
         {bi, ""} <- Integer.parse(b, 16) do
      rgb(ri, gi, bi)
    else
      _ -> rgb(45, 55, 72)
    end
  end

  defp resolve_color(
         "#" <> <<r::binary-size(2), g::binary-size(2), b::binary-size(2), a::binary-size(2)>>
       ) do
    with {ri, ""} <- Integer.parse(r, 16),
         {gi, ""} <- Integer.parse(g, 16),
         {bi, ""} <- Integer.parse(b, 16),
         {ai, ""} <- Integer.parse(a, 16) do
      rgb(ri, gi, bi, ai)
    else
      _ -> rgb(45, 55, 72)
    end
  end

  defp resolve_color({r, g, b}), do: rgb(r, g, b)
  defp resolve_color({r, g, b, a}), do: rgb(r, g, b, a)
  defp resolve_color(color), do: color

  defp draw_tianzige_grid(size, padding, colors) do
    {border_w, cross_w, diag_w} = grid_stroke_widths(size)
    half = div(size, 2)
    far = size - padding

    rect(padding, padding, size - 2 * padding, size - 2 * padding,
      stroke: colors.border,
      stroke_width: border_w,
      fill: nil
    )

    line(half, padding, half, far, stroke: colors.grid, stroke_width: cross_w)
    line(padding, half, far, half, stroke: colors.grid, stroke_width: cross_w)
    line(padding, padding, far, far, stroke: colors.grid, stroke_width: diag_w)
    line(far, padding, padding, far, stroke: colors.grid, stroke_width: diag_w)
  end

  defp format_reason(reason) when is_binary(reason), do: non_empty_or(reason, "Unknown error")
  defp format_reason(reason), do: inspect(reason)

  defp format_failure(kind, reason, stacktrace) do
    kind
    |> Exception.format(reason, stacktrace)
    |> non_empty_or(inspect({kind, reason}))
  end

  defp non_empty_or(text, fallback) do
    case String.trim(text) do
      "" -> fallback
      trimmed -> trimmed
    end
  end
end
