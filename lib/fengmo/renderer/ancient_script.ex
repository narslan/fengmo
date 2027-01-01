defmodule Fengmo.Renderer.AncientScript do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Fengmo.{BlendendText, Renderer}

  @impl true
  def render(glyph, opts \\ [])

  def render(glyph, opts) when is_binary(glyph), do: render([glyph], opts)

  def render(candidates, opts) when is_list(candidates) do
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
      colors = Renderer.resolve_colors(opts)

      scripts = [
        {:oracle, "甲骨文 · Oracle"},
        {:bronze, "金文 · Bronze"},
        {:seal, "小篆 · Seal"}
      ]

      Renderer.safe_draw([label: :ancient_script], fn ->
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
        |> Renderer.handle_draw_result()
      end)
    end
  end
end
