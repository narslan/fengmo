defmodule Fengmo.Renderer.DictionaryCompoundCard do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Fengmo.{BlendendText, Renderer}

  @impl true
  @doc """
  Renders a compound or vocabulary flashcard onto a crisp 2x Blend2D canvas using
  `Fandol Kai` (with `LXGW WenKai TC` fallback) for Chinese headwords, `Alegreya` (Italic)
  for Pinyin, and `Alegreya Sans` for wrapped English definitions.
  """
  @spec render(map(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render(entry, opts \\ []) when is_map(entry) do
    width = Keyword.get(opts, :width, 760)
    max_lines = Keyword.get(opts, :max_lines, 3)
    pinyin_family = Keyword.get(opts, :pinyin_family, "Alegreya")
    pinyin_style = Keyword.get(opts, :pinyin_style, "Italic")
    body_family = Keyword.get(opts, :body_family, "Alegreya Sans")
    colors = Renderer.resolve_colors(opts)

    simplified = Map.get(entry, :simplified) || Map.get(entry, "simplified") || ""
    traditional = Map.get(entry, :traditional) || Map.get(entry, "traditional") || simplified
    pinyin = Map.get(entry, :pinyin_marked) || Map.get(entry, :pinyin) || ""

    definitions =
      case Map.get(entry, :definitions) || Map.get(entry, "definitions") do
        list when is_list(list) -> Enum.join(list, "; ")
        bin when is_binary(bin) -> bin
        _ -> ""
      end

    pad_x = 22
    accent_w = 5
    content_x = pad_x + accent_w + 12
    content_w = width - content_x - pad_x
    header_y = 48
    divider_y = 66
    body_start_y = 98
    line_height = 33
    bottom_pad = 20

    Renderer.safe_draw([label: :dictionary_compound_card], fn ->
      head_fonts = BlendendText.font_pair(42, latin_family: body_family, latin_style: "Regular")
      trad_fonts = BlendendText.font_pair(32, latin_family: body_family, latin_style: "Regular")

      pinyin_fonts =
        BlendendText.font_pair(29, latin_family: pinyin_family, latin_style: pinyin_style)

      body_fonts = BlendendText.font_pair(25, latin_family: body_family, latin_style: "Regular")

      wrapped_lines =
        BlendendText.wrap_text(body_fonts, definitions, content_w, max_lines: max_lines)

      line_count = max(length(wrapped_lines), 1)
      height = body_start_y + (line_count - 1) * line_height + bottom_pad

      draw width, height do
        clear(fill: colors.bg)

        # Full-bleed left calligraphy accent bar (outer border is handled cleanly by CSS)
        rect(0, 0, accent_w, height, fill: colors.active)

        # Simplified headword
        BlendendText.draw_text(head_fonts, content_x, header_y, simplified, fill: colors.ink)
        cursor_x = content_x + BlendendText.measure_width(head_fonts, simplified) + 12.0

        # Optional traditional variant
        cursor_x =
          if traditional != "" and traditional != simplified do
            trad_label = "[#{traditional}]"

            BlendendText.draw_text(trad_fonts, cursor_x, header_y - 2, trad_label,
              fill: colors.muted
            )

            cursor_x + BlendendText.measure_width(trad_fonts, trad_label) + 14.0
          else
            cursor_x + 4.0
          end

        # Pinyin pronunciation
        if pinyin != "" do
          BlendendText.draw_text(pinyin_fonts, cursor_x, header_y - 2, pinyin,
            fill: colors.active
          )
        end

        # Subtle rule separating headword row from definitions
        line(content_x, divider_y, width - pad_x, divider_y,
          stroke: colors.divider,
          stroke_width: 1.5
        )

        # Wrapped English definitions
        Enum.each(Enum.with_index(wrapped_lines), fn {line_str, idx} ->
          y = body_start_y + idx * line_height
          BlendendText.draw_text(body_fonts, content_x, y, line_str, fill: colors.ink)
        end)
      end
      |> Renderer.handle_draw_result()
    end)
  end
end
