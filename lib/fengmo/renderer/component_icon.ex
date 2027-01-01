defmodule Fengmo.Renderer.ComponentIcon do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Fengmo.{BlendendText, Renderer}

  @impl true
  @doc """
  Renders a compact Blend2D Tianzige icon for a decomposition component or radical.
  Prefers SVG stroke paths from the database `strokes` column; falls back to glyph typography
  when stroke paths are unavailable.
  """
  @spec render(String.t(), [String.t()] | nil, keyword()) ::
          {:ok, String.t()} | {:error, String.t()}
  def render(glyph, strokes, opts \\ []) when is_binary(glyph) do
    size = Keyword.get(opts, :size, 96)
    padding = Keyword.get(opts, :padding, 8)
    colors = Renderer.resolve_colors(opts)

    if is_list(strokes) and strokes != [] do
      Renderer.render_strokes(strokes,
        size: size,
        padding: padding,
        grid_color: colors.grid,
        border_color: colors.border,
        bg_color: colors.bg,
        stroke_color: colors.stroke
      )
    else
      Renderer.safe_draw([label: :component_icon],fn ->
        fonts = BlendendText.font_pair(round(size * 0.6))

        draw size, size do
          clear(fill: colors.bg)
          Renderer.draw_tianzige_grid(size, padding, colors)

          BlendendText.draw_text(fonts, round(size * 0.2), round(size * 0.73), glyph,
            fill: colors.ink
          )
        end
        |> Renderer.handle_draw_result()
      end)
    end
  end
end
