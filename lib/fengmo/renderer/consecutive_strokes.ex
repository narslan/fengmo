defmodule Fengmo.Renderer.ConsecutiveStrokes do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Fengmo.Renderer

  @impl true
  @doc """
  Renders consecutive cumulative stroke order steps for a character.
  Returns `{:ok, [%{step: 1, total: N, image_base64: "..."}]}` or `{:error, reason}`.
  """
  @spec render([String.t()], keyword()) :: {:ok, [map()]} | {:error, String.t()}
  def render(strokes, opts \\ [])

  def render([], _opts), do: {:ok, []}

  def render(strokes, opts) when is_list(strokes) do
    size = Keyword.get(opts, :size, 140)
    padding = Keyword.get(opts, :padding, 12)
    colors = Renderer.resolve_colors(opts)
    total = length(strokes)

    Renderer.safe_draw([label: :consecutive_strokes], fn ->
      paths = Enum.map(strokes, &Renderer.build_stroke_path(&1, size, padding))

      1..total
      |> Enum.reduce_while({:ok, []}, fn step, {:ok, acc} ->
        result =
          draw size, size do
            clear(fill: colors.bg)
            Renderer.draw_tianzige_grid(size, padding, colors)

            Enum.each(Enum.take(paths, step - 1), &fill_path(&1, fill: colors.stroke))
            fill_path(Enum.at(paths, step - 1), fill: colors.active)
          end

        case result do
          {:ok, base64} ->
            {:cont, {:ok, [%{step: step, total: total, image_base64: base64} | acc]}}

          {:error, reason} ->
            msg = if is_binary(reason), do: reason, else: inspect(reason)
            {:halt, {:error, "Step #{step} render failed: #{msg}"}}
        end
      end)
      |> case do
        {:ok, steps} -> {:ok, Enum.reverse(steps)}
        error -> error
      end
    end)
  end
end
