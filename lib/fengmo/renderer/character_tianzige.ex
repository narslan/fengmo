defmodule Fengmo.Renderer.CharacterTianZiGe do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Fengmo.Renderer

  @impl true
  @doc """
  Renders all strokes of a character together on a single Tianzige canvas.
  """
  @spec render([String.t()], keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render(strokes, opts \\ [])

  def render([], _opts), do: {:error, "No strokes provided"}

  def render(strokes, opts) when is_list(strokes) do
    size = Keyword.get(opts, :size, 700)
    padding = Keyword.get(opts, :padding, 28)
    colors = Renderer.resolve_colors(opts)

    Renderer.safe_draw([label: :character_tianzige], fn ->
      paths = Enum.map(strokes, &Renderer.build_stroke_path(&1, size, padding))

      draw size, size do
        clear(fill: colors.bg)
        Renderer.draw_tianzige_grid(size, padding, colors)
        Enum.each(paths, &fill_path(&1, fill: colors.stroke))
      end
      |> Renderer.handle_draw_result()
    end)
  end
end
