defmodule Fengmo.SwatchBadge do
  @moduledoc """
  Renders compact, fixed-dimension PNG swatch badges with Blendend for
  palette history pills and compact palette previews.
  """
  use Blendend.Draw

  @doc """
  Renders a compact horizontal swatch strip (`width` × `height`, default `64×18`)
  showing the palette's colors side-by-side inside a rounded border.
  Returns `{:ok, base64}` or `{:error, reason}`.
  """
  @spec render(BlendendPalette.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def render(%BlendendPalette{colors: colors} = palette, opts \\ []) do
    width = Keyword.get(opts, :width, 64)
    height = Keyword.get(opts, :height, 18)
    radius = Keyword.get(opts, :radius, 4)

    swatches =
      case colors do
        [_ | _] -> colors
        _ -> [palette.background || "#cccccc", palette.stroke || "#333333"]
      end

    border_hex = palette.stroke || "#78716c"
    count = length(swatches)
    step_w = width / count

    try do
      draw width, height do
        clear(fill: rgb(0, 0, 0, 0))

        with_clip 0, 0, width, height do
          Enum.each(Enum.with_index(swatches), fn {hex, idx} ->
            x = idx * step_w
            # Overlap by 0.5px to prevent subpixel seam lines between adjacent bars
            w = step_w + 0.5
            rect(x, 0, w, height, fill: parse_hex_rgb(hex))
          end)
        end

        round_rect(0.5, 0.5, width - 1.0, height - 1.0, radius, radius,
          stroke: parse_hex_rgb(border_hex),
          stroke_width: 1
        )
      end
    catch
      kind, reason ->
        {:error, Exception.format(kind, reason, __STACKTRACE__)}
    end
  end

  defp parse_hex_rgb("#" <> <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>>) do
    with {ri, ""} <- Integer.parse(r, 16),
         {gi, ""} <- Integer.parse(g, 16),
         {bi, ""} <- Integer.parse(b, 16) do
      rgb(ri, gi, bi)
    else
      _ -> rgb(120, 113, 108)
    end
  end

  defp parse_hex_rgb(
         "#" <> <<r::binary-size(2), g::binary-size(2), b::binary-size(2), a::binary-size(2)>>
       ) do
    with {ri, ""} <- Integer.parse(r, 16),
         {gi, ""} <- Integer.parse(g, 16),
         {bi, ""} <- Integer.parse(b, 16),
         {ai, ""} <- Integer.parse(a, 16) do
      rgb(ri, gi, bi, ai)
    else
      _ -> rgb(120, 113, 108)
    end
  end

  defp parse_hex_rgb(_), do: rgb(120, 113, 108)
end
