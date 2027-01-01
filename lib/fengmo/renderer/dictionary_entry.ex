defmodule Fengmo.Renderer.DictionaryEntry do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Fengmo.{BlendendText, Renderer}

  @impl true
  @doc """
  Renders a full CC-CEDICT dictionary entry card onto a crisp 2x Blend2D canvas using
  `Fandol Kai` (with `LXGW WenKai TC` fallback) for Chinese headwords, `Alegreya` (Italic)
  for tone-marked Pinyin stacked cleanly beneath the headwords, and `Alegreya Sans`
  with hanging indents for numbered senses.
  """
  @spec render(map(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render(entry, opts \\ []) when is_map(entry) do
    width = Keyword.get(opts, :width, 960)
    pinyin_family = Keyword.get(opts, :pinyin_family, "Alegreya")
    pinyin_style = Keyword.get(opts, :pinyin_style, "Italic")
    body_family = Keyword.get(opts, :body_family, "Alegreya Sans")
    colors = Renderer.resolve_colors(opts)

    simplified = Map.get(entry, :simplified) || Map.get(entry, "simplified") || ""
    traditional = Map.get(entry, :traditional) || Map.get(entry, "traditional") || simplified
    pinyin_marked = Map.get(entry, :pinyin_marked) || Map.get(entry, "pinyin_marked") || ""
    pinyin_num = Map.get(entry, :pinyin) || Map.get(entry, "pinyin") || ""
    primary_pinyin = if pinyin_marked != "", do: pinyin_marked, else: pinyin_num

    raw_defs =
      case Map.get(entry, :definitions) || Map.get(entry, "definitions") do
        list when is_list(list) -> list
        bin when is_binary(bin) and bin != "" -> [bin]
        _ -> []
      end

    pad_x = 24
    accent_w = 5
    content_x = pad_x + accent_w + 14
    content_w = width - content_x - pad_x
    header_y = 48
    pinyin_y = 82
    has_pinyin? = primary_pinyin != ""
    divider_y = if has_pinyin?, do: 98, else: 68
    body_start_y = divider_y + 32
    line_height = 34
    sense_gap = 5
    bottom_pad = 22
    indent_w = 34

    Renderer.safe_draw([label: :dictionary_entry], fn ->
      head_fonts = BlendendText.font_pair(46, latin_family: body_family, latin_style: "Regular")
      trad_fonts = BlendendText.font_pair(35, latin_family: body_family, latin_style: "Regular")

      pinyin_fonts =
        BlendendText.font_pair(28, latin_family: pinyin_family, latin_style: pinyin_style)

      body_fonts = BlendendText.font_pair(36, latin_family: body_family, latin_style: "Regular")

      sense_num_fonts =
        BlendendText.font_pair(30, latin_family: body_family, latin_style: "Medium")

      positioned_senses =
        raw_defs
        |> Enum.with_index(1)
        |> Enum.reduce({[], body_start_y}, fn {def_text, sense_idx}, {acc, cur_y} ->
          wrapped =
            BlendendText.wrap_text(body_fonts, def_text, content_w - indent_w, max_lines: 6)

          wrapped = if wrapped == [], do: [""], else: wrapped

          {next_acc, next_y} =
            wrapped
            |> Enum.with_index()
            |> Enum.reduce({acc, cur_y}, fn {line_str, line_idx}, {line_acc, y} ->
              prefix = if line_idx == 0, do: "#{sense_idx}.", else: nil
              {[{y, prefix, line_str} | line_acc], y + line_height}
            end)

          {next_acc, next_y + sense_gap}
        end)
        |> elem(0)
        |> Enum.reverse()

      last_y =
        case List.last(positioned_senses) do
          {y, _, _} -> y
          nil -> body_start_y
        end

      height = last_y + bottom_pad

      draw width, height do
        clear(fill: colors.bg)

        # Full-bleed left calligraphy accent bar (outer border is handled cleanly by CSS)
        rect(0, 0, accent_w, height, fill: colors.active)

        # Simplified headword
        BlendendText.draw_text(head_fonts, content_x, header_y, simplified, fill: colors.ink)
        cursor_x = content_x + BlendendText.measure_width(head_fonts, simplified) + 12.0

        # Optional traditional variant beside simplified headword
        if traditional != "" and traditional != simplified do
          trad_label = "[#{traditional}]"

          BlendendText.draw_text(trad_fonts, cursor_x, header_y - 2, trad_label,
            fill: colors.muted
          )
        end

        # Pinyin stacked directly beneath the simplified headword
        if has_pinyin? do
          BlendendText.draw_text(pinyin_fonts, content_x, pinyin_y, primary_pinyin,
            fill: colors.active
          )
        end

        # Divider between headword/pinyin block and numbered senses
        line(content_x, divider_y, width - pad_x, divider_y,
          stroke: colors.divider,
          stroke_width: 1.5
        )

        # Numbered definitions with hanging indents
        Enum.each(positioned_senses, fn {y, prefix, line_str} ->
          if prefix do
            BlendendText.draw_text(sense_num_fonts, content_x, y, prefix, fill: colors.muted)
          end

          BlendendText.draw_text(body_fonts, content_x + indent_w, y, line_str, fill: colors.ink)
        end)
      end
      |> Renderer.handle_draw_result()
    end)
  end
end
