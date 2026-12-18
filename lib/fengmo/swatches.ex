defmodule Fengmo.Swatches do
  @moduledoc """
  Render color swatches + labels using blendend.
  """
  use Blendend.Draw
  import BlendendFont

  @cols_per_row 6
  @box 160
  @pad 40

  @doc """
  Render swatches from a palette. Expects a map with `"colors"` or `"values"`,
  or a list of color maps like `%{"hex" => "#rrggbb", "label" => "name"}`.
  """

  def render(%BlendendPalette{} = palette), do: do_render(palette)

  defp do_render(%BlendendPalette{} = palette) do
    {width, height} = dims(palette.colors)

    draw width, height do
      background_color =
        if palette.background do
          {r, g, b} = hex_to_rgb(palette.background)
          rgb(r, g, b)
        else
          rgb(245, 245, 245)
        end

      clear(fill: background_color)

      stroke_color =
        if palette.stroke do
          {r, g, b} = hex_to_rgb(palette.stroke)
          rgb(r, g, b)
        else
          rgb(0, 0, 0)
        end

      monospace_regular = font("Maple Mono", 12.0)
      sans_regular = font("Maple Mono", 20.0)

      # IO.inspect(sans_regular)
      label = palette.name |> String.replace("_", " ") |> String.capitalize()

      {rr, rb, bb, _} = Blendend.Style.Color.components!(background_color)
      {rs, gs, bs, _} = Blendend.Style.Color.components!(stroke_color)

      text(
        monospace_regular,
        width * 0.5,
        height * 0.05,
        "background (rgb): #{rr}, #{rb}, #{bb}",
        fill: stroke_color
      )

      text(
        monospace_regular,
        width * 0.5,
        height * 0.05 + 12,
        "stroke     (rgb): #{rs}, #{gs}, #{bs}",
        fill: stroke_color
      )

      text(sans_regular, width * 0.05, height * 0.05, label, fill: stroke_color)

      Enum.with_index(palette.colors, fn color, idx ->
        row = div(idx, @cols_per_row)
        col = rem(idx, @cols_per_row)
        x = @pad + col * @box
        y = 2 * @pad + 2 * row * @box
        {r, g, b} = hex_to_rgb(color)
        {h, s, v} = hex_to_hsv(color)
        h_disp = round(h)
        s_disp = :erlang.float_to_binary(s, decimals: 2)
        v_disp = :erlang.float_to_binary(v, decimals: 2)
        rect(x, y, @box - @pad, @box - @pad + 10, fill: rgb(r, g, b))
        rect(x, y, @box - @pad, @box - @pad + 10, stroke: stroke_color, stroke_width: 0.1)

        text(monospace_regular, x, y + @box + @pad - 20, "hsv: #{h_disp}, #{s_disp}, #{v_disp}",
          fill: stroke_color
        )

        text(monospace_regular, x, y + @box + @pad, "rgb: #{r}, #{g}, #{b}", fill: stroke_color)

        Fengmo.Demos.EgyptianTombCeiling.flower(
          x + (@box - @pad) / 2,
          y + @box + 3 * @pad - 20,
          100,
          rgb(r, g, b)
        )
      end)
    end
  end

  def hex_to_rgb(<<"#", h::binary-size(6)>>) do
    <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>> = h
    {String.to_integer(r, 16), String.to_integer(g, 16), String.to_integer(b, 16)}
  end

  defp dims(palette) do
    count = length(palette)
    rows = div(count + @cols_per_row - 1, @cols_per_row)
    width = @cols_per_row * @box + @pad * 2
    height = rows * @box + @pad * 12
    {width, height}
  end

  def hex_to_hsv("#" <> <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>>) do
    r = String.to_integer(r, 16) / 255.0
    g = String.to_integer(g, 16) / 255.0
    b = String.to_integer(b, 16) / 255.0

    maxc = max(r, max(g, b))
    minc = min(r, min(g, b))
    delta = maxc - minc

    h =
      cond do
        delta == 0.0 -> 0.0
        maxc == r -> 60.0 * :math.fmod((g - b) / delta, 6.0)
        maxc == g -> 60.0 * ((b - r) / delta + 2.0)
        true -> 60.0 * ((r - g) / delta + 4.0)
      end
      |> normalize_hue()

    s = if maxc == 0.0, do: 0.0, else: delta / maxc
    v = maxc

    {h, s, v}
  end

  defp normalize_hue(h) when h < 0.0, do: h + 360.0
  defp normalize_hue(h), do: h
end
