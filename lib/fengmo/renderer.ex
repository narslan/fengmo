defmodule Fengmo.Renderer do
  use Blendend.Draw
  alias Blendend.Path
  alias Fengmo.BlendendText

  @moduledoc """
  Evaluates Blendend.Draw code and returns base64-encoded PNG output.
  Provides character rendering via typography and vector stroke path construction,
  with built-in `:light` (Xuan paper) and `:dark` (Ink stone) theme palettes.
  """
  defp theme_palette(:dark) do
    %{
      bg: {38, 35, 32},
      grid: {63, 58, 53},
      border: {87, 80, 73},
      divider: {56, 51, 46},
      ink: {245, 243, 239},
      muted: {168, 162, 158},
      active: {239, 68, 68}
    }
  end

  defp theme_palette(_light) do
    %{
      bg: {250, 248, 245},
      grid: {235, 220, 210},
      border: {210, 180, 170},
      divider: {236, 226, 216},
      ink: {45, 55, 72},
      muted: {100, 116, 139},
      active: {215, 38, 56}
    }
  end

  @doc """
  Renders text or character strokes onto a 700×700 Tianzige (田字格) canvas.

  Options:
    * `:strokes` - list of SVG path strings (`[svg_path, ...]`)
    * `:theme` - `:light` (default) or `:dark`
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
    palette = theme_palette(Keyword.get(opts, :theme, :light))

    bg_color = opts |> Keyword.get(:bg_color, palette.bg) |> resolve_color()
    grid_color = opts |> Keyword.get(:grid_color, palette.grid) |> resolve_color()
    border_color = opts |> Keyword.get(:border_color, palette.border) |> resolve_color()
    ink_color = opts |> Keyword.get(:ink_color, palette.ink) |> resolve_color()

    {font_size, x, y} =
      cond do
        len <= 1 -> {400, 150, 520}
        len == 2 -> {230, 120, 440}
        len == 3 -> {160, 110, 410}
        true -> {110, 110, 390}
      end

    {bw, cw, dw} = grid_stroke_widths(size)

    try do
      fonts = BlendendText.font_pair(font_size, latin_style: "Regular")

      draw_x =
        if len == 1 do
          x
        else
          max(padding + 12.0, (size - BlendendText.measure_width(fonts, trimmed)) / 2.0)
        end

      result =
        draw size, size do
          clear(fill: bg_color)
          draw_tianzige_grid(size, padding, border_color, grid_color, bw, cw, dw)
          BlendendText.draw_text(fonts, draw_x, y, trimmed, fill: ink_color)
        end

      handle_draw_result(result)
    rescue
      e -> {:error, format_failure(:error, e, __STACKTRACE__)}
    catch
      kind, reason -> {:error, format_failure(kind, reason, __STACKTRACE__)}
    end
  end

  @doc """
  Renders a multi-syllabic Chinese phrase horizontally with tone-marked pinyin
  centered above each character, allowing adjustable character size and color.
  """
  @spec render_phrase([map() | String.t()], keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render_phrase(syllables, opts \\ [])

  def render_phrase([], _opts), do: {:error, "No phrase syllables provided"}

  def render_phrase(syllables, opts) when is_list(syllables) do
    normalized =
      Enum.map(syllables, fn
        %{glyph: g} = s ->
          %{glyph: g, pinyin: Map.get(s, :pinyin) || "", tone: Map.get(s, :tone)}

        g when is_binary(g) ->
          %{glyph: g, pinyin: "", tone: nil}
      end)

    theme = Keyword.get(opts, :theme, :light)
    palette = theme_palette(theme)

    char_size = opts |> Keyword.get(:char_size, 88) |> max(44) |> min(140)
    show_pinyin = Keyword.get(opts, :show_pinyin, true)
    color_opt = Keyword.get(opts, :color, palette.ink)

    bg_color = opts |> Keyword.get(:bg_color, palette.bg) |> resolve_color()
    border_color = opts |> Keyword.get(:border_color, palette.border) |> resolve_color()
    divider_color = opts |> Keyword.get(:divider_color, palette.grid) |> resolve_color()

    muted_pinyin_default = if theme == :dark, do: {168, 162, 158}, else: {100, 116, 139}
    muted_pinyin_color = resolve_color(muted_pinyin_default)

    pinyin_size = max(round(char_size * 0.28), 16)
    max_per_row = 6
    count = length(normalized)
    cols = min(count, max_per_row)
    rows = div(count + max_per_row - 1, max_per_row)

    try do
      char_fonts = BlendendText.font_pair(char_size, latin_style: "Regular")
      pinyin_fonts = BlendendText.font_pair(pinyin_size, latin_style: "Regular")

      max_pinyin_w =
        if show_pinyin do
          normalized
          |> Enum.map(fn s -> BlendendText.measure_width(pinyin_fonts, s.pinyin) end)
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

      result =
        draw width, height do
          clear(fill: bg_color)

          rect(
            2,
            2,
            width - 4,
            height - 4,
            stroke: border_color,
            stroke_width: 2,
            fill: nil
          )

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

              BlendendText.draw_text(
                pinyin_fonts,
                cx - py_w / 2.0,
                py_y,
                syl.pinyin,
                fill: py_col
              )

              guide_y = cell_top + pinyin_band_h - 4

              line(cell_left + 10, guide_y, cell_left + cell_w - 10, guide_y,
                stroke: divider_color,
                stroke_width: 1
              )
            end

            han_w = BlendendText.measure_width(char_fonts, syl.glyph)
            han_y = cell_top + pinyin_band_h + round(char_size * 0.94)

            BlendendText.draw_text(
              char_fonts,
              cx - han_w / 2.0,
              han_y,
              syl.glyph,
              fill: char_col
            )
          end)
        end

      handle_draw_result(result)
    rescue
      e -> {:error, format_failure(:error, e, __STACKTRACE__)}
    catch
      kind, reason -> {:error, format_failure(kind, reason, __STACKTRACE__)}
    end
  end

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

    tokens = String.split(stroke, ~r/[,\s]+/, trim: true)
    path = Path.new!()
    parse_stroke_tokens(tokens, path, tx, ty)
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
    palette = theme_palette(Keyword.get(opts, :theme, :light))
    size = Keyword.get(opts, :size, 140)
    padding = Keyword.get(opts, :padding, 12)
    grid_color = opts |> Keyword.get(:grid_color, palette.grid) |> resolve_color()
    border_color = opts |> Keyword.get(:border_color, palette.border) |> resolve_color()
    bg_color = opts |> Keyword.get(:bg_color, palette.bg) |> resolve_color()
    ink_color = opts |> Keyword.get(:ink_color, palette.ink) |> resolve_color()
    active_color = opts |> Keyword.get(:active_color, palette.active) |> resolve_color()

    total = length(strokes)

    try do
      paths = Enum.map(strokes, &build_stroke_path(&1, size, padding))

      steps =
        Enum.map(1..total, fn step ->
          result =
            draw size, size do
              clear(fill: bg_color)

              draw_tianzige_grid(size, padding, border_color, grid_color, 1.5, 1, 0.5)

              # Render completed strokes up to step - 1 in ink color
              Enum.each(Enum.take(paths, step - 1), fn p ->
                fill_path(p, fill: ink_color)
              end)

              # Render current active stroke in seal red
              curr_path = Enum.at(paths, step - 1)
              fill_path(curr_path, fill: active_color)
            end

          case result do
            {:ok, base64} ->
              %{step: step, total: total, image_base64: base64}

            {:error, reason} ->
              raise "Step #{step} render failed: #{inspect(reason)}"
          end
        end)

      {:ok, steps}
    rescue
      e -> {:error, format_failure(:error, e, __STACKTRACE__)}
    catch
      kind, reason -> {:error, format_failure(kind, reason, __STACKTRACE__)}
    end
  end

  @doc """
  Renders all strokes of a character together on a single canvas.
  """
  @spec render_strokes([String.t()], keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render_strokes(strokes, opts \\ [])

  def render_strokes([], _opts), do: {:error, "No strokes provided"}

  def render_strokes(strokes, opts) when is_list(strokes) do
    palette = theme_palette(Keyword.get(opts, :theme, :light))
    size = Keyword.get(opts, :size, 700)
    padding = Keyword.get(opts, :padding, 28)
    grid_color = opts |> Keyword.get(:grid_color, palette.grid) |> resolve_color()
    border_color = opts |> Keyword.get(:border_color, palette.border) |> resolve_color()
    bg_color = opts |> Keyword.get(:bg_color, palette.bg) |> resolve_color()
    ink_color = opts |> Keyword.get(:ink_color, palette.ink) |> resolve_color()

    {bw, cw, dw} = grid_stroke_widths(size)

    try do
      paths = Enum.map(strokes, &build_stroke_path(&1, size, padding))

      result =
        draw size, size do
          clear(fill: bg_color)
          draw_tianzige_grid(size, padding, border_color, grid_color, bw, cw, dw)

          Enum.each(paths, fn p ->
            fill_path(p, fill: ink_color)
          end)
        end

      handle_draw_result(result)
    rescue
      e -> {:error, format_failure(:error, e, __STACKTRACE__)}
    catch
      kind, reason -> {:error, format_failure(kind, reason, __STACKTRACE__)}
    end
  end

  defp phrase_syllable_colors(color_opt, _tone, muted_pinyin_color) do
    {resolve_phrase_color(color_opt), muted_pinyin_color}
  end

  defp resolve_phrase_color("#" <> hex) when byte_size(hex) == 6 do
    case {Integer.parse(String.slice(hex, 0, 2), 16), Integer.parse(String.slice(hex, 2, 2), 16),
          Integer.parse(String.slice(hex, 4, 2), 16)} do
      {{r, ""}, {g, ""}, {b, ""}} -> rgb(r, g, b)
      _ -> rgb(45, 55, 72)
    end
  end

  defp resolve_phrase_color(other), do: resolve_color(other)

  @doc """
  Renders a compact Blend2D Tianzige icon for a decomposition component or radical.
  Prefers SVG stroke paths from the database `strokes` column; falls back to glyph typography
  when stroke paths are unavailable.
  """
  @spec render_component_icon(String.t(), [String.t()], keyword()) ::
          {:ok, String.t()} | {:error, String.t()}
  def render_component_icon(glyph, strokes, opts \\ []) when is_binary(glyph) do
    palette = theme_palette(Keyword.get(opts, :theme, :light))
    size = Keyword.get(opts, :size, 96)
    padding = Keyword.get(opts, :padding, 8)
    grid_color = opts |> Keyword.get(:grid_color, palette.grid) |> resolve_color()
    border_color = opts |> Keyword.get(:border_color, palette.border) |> resolve_color()
    bg_color = opts |> Keyword.get(:bg_color, palette.bg) |> resolve_color()
    ink_color = opts |> Keyword.get(:ink_color, palette.ink) |> resolve_color()

    if is_list(strokes) and strokes != [] do
      render_strokes(strokes,
        size: size,
        padding: padding,
        grid_color: grid_color,
        border_color: border_color,
        bg_color: bg_color,
        ink_color: ink_color
      )
    else
      {bw, cw, dw} = grid_stroke_widths(size)

      try do
        fonts = BlendendText.font_pair(round(size * 0.6))

        result =
          draw size, size do
            clear(fill: bg_color)
            draw_tianzige_grid(size, padding, border_color, grid_color, bw, cw, dw)

            BlendendText.draw_text(fonts, round(size * 0.2), round(size * 0.73), glyph,
              fill: ink_color
            )
          end

        handle_draw_result(result)
      rescue
        e -> {:error, format_failure(:error, e, __STACKTRACE__)}
      catch
        kind, reason -> {:error, format_failure(kind, reason, __STACKTRACE__)}
      end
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
      palette = theme_palette(Keyword.get(opts, :theme, :light))

      cell_size = Keyword.get(opts, :cell_size, 170)
      label_band = 34
      width = cell_size * 3
      height = cell_size + label_band

      bg_color = opts |> Keyword.get(:bg_color, palette.bg) |> resolve_color()
      ink_color = opts |> Keyword.get(:ink_color, palette.ink) |> resolve_color()
      muted_color = opts |> Keyword.get(:muted_color, palette.muted) |> resolve_color()
      divider_color = opts |> Keyword.get(:divider_color, palette.divider) |> resolve_color()

      scripts = [
        {:oracle, "甲骨文 · Oracle"},
        {:bronze, "金文 · Bronze"},
        {:seal, "小篆 · Seal"}
      ]

      try do
        ancient_fonts = BlendendText.fonts_ancient(round(cell_size * 0.56))
        label_fonts = BlendendText.font_pair(14, latin_style: "Regular")
        fallback_fonts = BlendendText.font_pair(round(cell_size * 0.32), latin_style: "Regular")

        result =
          draw width, height do
            clear(fill: bg_color)

            Enum.each(Enum.with_index(scripts), fn {{key, label}, idx} ->
              left = idx * cell_size
              cx = left + cell_size / 2.0

              if idx > 0 do
                line(left, 14, left, height - 14, stroke: divider_color, stroke_width: 1)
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
                    fill: muted_color
                  )

                matched_glyph ->
                  glyph_w =
                    case Blendend.Text.metrics(font, matched_glyph) do
                      {:ok, %{"advance_x" => adv}} when adv > 0 -> adv
                      _ -> cell_size * 0.56
                    end

                  glyph_x = cx - glyph_w / 2.0
                  glyph_y = round(cell_size * 0.72)
                  text(font, glyph_x, glyph_y, matched_glyph, fill: ink_color)
              end

              label_w = BlendendText.measure_width(label_fonts, label)
              label_y = cell_size + 20

              BlendendText.draw_text(
                label_fonts,
                cx - label_w / 2.0,
                label_y,
                label,
                fill: muted_color
              )
            end)
          end

        handle_draw_result(result)
      rescue
        e -> {:error, format_failure(:error, e, __STACKTRACE__)}
      catch
        kind, reason -> {:error, format_failure(kind, reason, __STACKTRACE__)}
      end
    end
  end

  defp handle_draw_result({:ok, base64}) when is_binary(base64), do: {:ok, base64}
  defp handle_draw_result({:error, reason}), do: {:error, format_reason(reason)}
  defp handle_draw_result(other), do: {:error, "unexpected result: #{inspect(other)}"}

  defp grid_stroke_widths(size) when size <= 200, do: {1.5, 1, 0.5}
  defp grid_stroke_widths(_size), do: {3, 2, 1}

  defp resolve_color({r, g, b}), do: rgb(r, g, b)
  defp resolve_color({r, g, b, a}), do: rgb(r, g, b, a)
  defp resolve_color(color), do: color

  defp draw_tianzige_grid(size, padding, border_color, grid_color, border_w, cross_w, diag_w) do
    rect(
      padding,
      padding,
      size - 2 * padding,
      size - 2 * padding,
      stroke: border_color,
      stroke_width: border_w,
      fill: nil
    )

    line(div(size, 2), padding, div(size, 2), size - padding,
      stroke: grid_color,
      stroke_width: cross_w
    )

    line(padding, div(size, 2), size - padding, div(size, 2),
      stroke: grid_color,
      stroke_width: cross_w
    )

    line(padding, padding, size - padding, size - padding,
      stroke: grid_color,
      stroke_width: diag_w
    )

    line(size - padding, padding, padding, size - padding,
      stroke: grid_color,
      stroke_width: diag_w
    )
  end

  defp format_reason(reason) when is_binary(reason) do
    reason = String.trim(reason)
    if reason == "", do: "Unknown error", else: reason
  end

  defp format_reason(reason), do: inspect(reason)

  defp format_failure(kind, reason, stacktrace) do
    formatted =
      kind
      |> Exception.format(reason, stacktrace)
      |> String.trim()

    if formatted == "", do: inspect({kind, reason}), else: formatted
  end
end
