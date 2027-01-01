defmodule Fengmo.Renderer.SwatchBadge do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Fengmo.Renderer

  @impl true

  @spec render(BlendendPalette.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def render(%BlendendPalette{colors: colors} = palette, opts \\ []) do
    width = Keyword.get(opts, :width, 64)
    height = Keyword.get(opts, :height, 18)
    radius = Keyword.get(opts, :radius, 4)

    swatches = if colors == [], do: ["#000000"], else: colors
    %{border: border_color} = Renderer.resolve_colors(palette: palette)
    step_w = width / length(swatches)

    Renderer.safe_draw([label: :swatch_badge], fn ->
      draw width, height do
        clear(fill: rgb(0, 0, 0, 0))

        with_clip 0, 0, width, height do
          Enum.each(Enum.with_index(swatches), fn {hex, idx} ->
            x = idx * step_w
            w = step_w + 0.5
            rect(x, 0, w, height, fill: Renderer.resolve_color(hex))
          end)
        end

        round_rect(0.5, 0.5, width - 1.0, height - 1.0, radius, radius,
          stroke: border_color,
          stroke_width: 1
        )
      end
      |> Renderer.handle_draw_result()
    end)
  end
end
