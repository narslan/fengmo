defmodule Fengmo.Renderer do
  use Blendend.Draw
  alias Blendend.Path

  @callback render(data :: term(), opts :: keyword()) ::
              {:ok, String.t() | [map()]} | {:error, String.t()}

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

  # --- Public API Delegations ---

  defdelegate render_ancient_script(glyph_or_candidates, opts \\ []),
    to: Fengmo.Renderer.AncientScript,
    as: :render

  defdelegate render_strokes(strokes, opts \\ []),
    to: Fengmo.Renderer.CharacterTianZiGe,
    as: :render

  defdelegate render_consecutive_strokes(strokes, opts \\ []),
    to: Fengmo.Renderer.ConsecutiveStrokes,
    as: :render

  defdelegate render_component_icon(glyph, strokes, opts \\ []),
    to: Fengmo.Renderer.ComponentIcon,
    as: :render

  defdelegate render_dictionary_entry_card(entry, opts \\ []),
    to: Fengmo.Renderer.DictionaryEntry,
    as: :render

  defdelegate render_compound_card(entry, opts \\ []),
    to: Fengmo.Renderer.DictionaryCompoundCard,
    as: :render

  defdelegate render_swatch_badge(palette, opts \\ []),
    to: Fengmo.Renderer.SwatchBadge,
    as: :render

  defdelegate render_palette_preview(palette, opts \\ []),
    to: Fengmo.Renderer.Swatches,
    as: :render

  defdelegate render_runtime_stats(opts \\ []),
    to: Fengmo.Renderer.RuntimeStats,
    as: :render_dynamic

  defdelegate render_runtime_system_info(opts \\ []),
    to: Fengmo.Renderer.RuntimeStats,
    as: :render_system

  # --- Shared Drawing Helpers for Submodules ---
  @doc """
  Executes a Blend2D drawing closure safely while measuring execution time
  and Blend2D memory/pipeline deltas via `Blendend.Runtime.measure/2`.

  Emits `[:fengmo, :renderer, :draw]` telemetry events with the `%Measurement{}`.
  """
  @spec safe_draw(keyword(), (-> result)) :: result | {:error, String.t()} when result: var
  def safe_draw(opts \\ [], fun)

  def safe_draw(fun, []) when is_function(fun, 0), do: safe_draw([], fun)

  def safe_draw(opts, fun) when is_list(opts) and is_function(fun, 0) do
    label = Keyword.get(opts, :label, :unnamed)

    try do
      {result, %Blendend.Runtime.Measurement{} = measurement} =
        Blendend.Runtime.measure(fun, label: label)

      :telemetry.execute(
        [:fengmo, :renderer, :draw],
        %{
          duration_us: measurement.duration_us,
          vm_used: measurement.after.vm_used,
          vm_used_delta: measurement.deltas.vm_used,
          zm_used: measurement.after.zm_used,
          dynamic_pipeline_count: measurement.after.dynamic_pipeline_count,
          dynamic_pipeline_delta: measurement.deltas.dynamic_pipeline_count
        },
        %{
          label: label,
          measurement: measurement,
          status: if(match?({:ok, _}, result), do: :ok, else: :error)
        }
      )

      result
    catch
      kind, reason -> {:error, format_failure(kind, reason, __STACKTRACE__)}
    end
  end

  def handle_draw_result({:ok, base64}) when is_binary(base64), do: {:ok, base64}
  def handle_draw_result({:error, reason}), do: {:error, format_reason(reason)}
  def handle_draw_result(other), do: {:error, "unexpected result: #{inspect(other)}"}

  def draw_tianzige_grid(size, padding, colors) do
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

  # --- Shared Palette & Color Resolution ---

  @doc """
  Resolves semantic Blend2D colors (`:bg`, `:grid`, `:border`, `:divider`,
  `:ink`, `:stroke`, `:muted`, `:active`) from `:palette` (`%BlendendPalette{}`),
  `:theme` (`:light` | `:dark`), and any explicit `*_color` overrides in `opts`.
  """
  @spec resolve_colors(keyword()) :: map()
  def resolve_colors(opts) do
    palette = resolve_base_palette(opts)

    Map.new(palette, fn {key, default_val} ->
      color = opts |> Keyword.get(:"#{key}_color", default_val) |> resolve_color()
      {key, color}
    end)
  end

  def resolve_color("#" <> <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>>) do
    with {ri, ""} <- Integer.parse(r, 16),
         {gi, ""} <- Integer.parse(g, 16),
         {bi, ""} <- Integer.parse(b, 16) do
      rgb(ri, gi, bi)
    else
      _ -> rgb(45, 55, 72)
    end
  end

  def resolve_color(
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

  def resolve_color({r, g, b}), do: rgb(r, g, b)
  def resolve_color({r, g, b, a}), do: rgb(r, g, b, a)
  def resolve_color(color), do: color

  # --- Private Helpers ---

  defp resolve_base_palette(opts) do
    case Keyword.get(opts, :palette) do
      %BlendendPalette{} = bp -> theme_palette(bp)
      theme when theme in [:dark, :light] -> theme_palette(theme)
      _ -> theme_palette(Keyword.get(opts, :theme, :light))
    end
  end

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

  defp grid_stroke_widths(size) when size <= 200, do: {1.5, 1, 0.5}
  defp grid_stroke_widths(_size), do: {3, 2, 1}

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
