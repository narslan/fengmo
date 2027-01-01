defmodule Fengmo.BlendendText do
  @moduledoc """
  Script-aware text rendering, measurement, and line wrapping for Blend2D canvases.

  Supports:
    * Simplified Han runs via `Fandol Kai` with automatic glyph fallback to `Lxgw Wen Kai Tc`
      (`Medium`) for Traditional Chinese characters missing from `Fandol Kai`
    * Latin/Pinyin/body runs via `Maple Mono` (default), `Alegreya`, or `Alegreya Sans`
    * Ancient script faces (`Culture Jiaguwen`, `Culture Jinwen`, `Culture Xiaozhuan`)

  Loaded `Blendend.Text.Face` resources are cached in `:persistent_term`.
  """

  use Blendend.Draw

  @han_family "Fandol Kai"
  @han_fallback_family "Lxgw Wen Kai Tc"
  @han_fallback_style "Regular"
  @latin_family "Maple Mono"
  @oracle_family "Culture Jiaguwen"
  @bronze_family "Culture Jinwen"
  @seal_family "Culture Xiaozhuan"

  @type modern_script :: :han | :han_fallback | :latin
  @type ancient_script :: :oracle | :bronze | :seal
  @type font_pair :: %{
          required(:han) => Blendend.Text.font(),
          required(:han_face) => Blendend.Text.Face.t(),
          optional(:han_fallback) => Blendend.Text.font() | nil,
          required(:latin) => Blendend.Text.font(),
          optional(:latin_family) => String.t()
        }
  @type ancient_entry :: %{font: Blendend.Text.font(), face: Blendend.Text.Face.t()}
  @type fonts_ancient :: %{
          oracle: ancient_entry(),
          bronze: ancient_entry(),
          seal: ancient_entry()
        }

  @doc """
  Builds a script-aware font bundle (`%{han: ..., han_face: ..., han_fallback: ..., latin: ...}`)
  at `size`.

  Options:
    * `:han_family` - primary font family for Han characters (default `"Fandol Kai"`)
    * `:han_style` - style for primary Han font (default `"Regular"`)
    * `:han_fallback_family` - fallback font family for Traditional Han glyphs missing from
      `han_family` (default `"Cw Te Xq Kai Zh"`)
    * `:han_fallback_style` - style for fallback Han font (default `"Medium"`)
    * `:latin_family` - font family for Latin/Pinyin runs (default `"Maple Mono"`)
    * `:latin_style` - style for Latin font (default `"Regular"`)
    * `:latin_size` - optional distinct point size for Latin runs (defaults to `size`)
  """
  @spec font_pair(number(), keyword()) :: font_pair()
  def font_pair(size, opts \\ []) do
    han_family = Keyword.get(opts, :han_family, @han_family)
    han_style = Keyword.get(opts, :han_style, "Regular")
    han_fallback_family = Keyword.get(opts, :han_fallback_family, @han_fallback_family)
    han_fallback_style = Keyword.get(opts, :han_fallback_style, @han_fallback_style)
    latin_family = Keyword.get(opts, :latin_family, @latin_family)
    latin_style = Keyword.get(opts, :latin_style, "Regular")
    latin_size = Keyword.get(opts, :latin_size, size)

    {:ok, %{path: han_path}} = BlendendFont.fetch(han_family, han_style)
    {:ok, %{path: latin_path}} = BlendendFont.fetch(latin_family, latin_style)

    han_face = load_cached_face(han_path)
    han_font = Blendend.Text.Font.create!(han_face, size)

    han_fallback =
      case BlendendFont.fetch(han_fallback_family, han_fallback_style) do
        {:ok, %{path: fallback_path}} -> load_cached_font(fallback_path, size)
        _ -> nil
      end

    %{
      han: han_font,
      han_face: han_face,
      han_fallback: han_fallback,
      latin: load_cached_font(latin_path, latin_size),
      latin_family: latin_family
    }
  end

  @doc """
  Builds `Blendend.Text.Font` and `Face` handles (`%{oracle: ..., bronze: ..., seal: ...}`) at `size`.
  """
  @spec fonts_ancient(number()) :: fonts_ancient()
  def fonts_ancient(size) do
    {:ok, %{path: oracle_path}} = BlendendFont.fetch("Chine", @oracle_family)
    {:ok, %{path: bronze_path}} = BlendendFont.fetch("Chine", @bronze_family)
    {:ok, %{path: seal_path}} = BlendendFont.fetch("Chine", @seal_family)

    %{
      oracle: load_cached_font_entry(oracle_path, size),
      bronze: load_cached_font_entry(bronze_path, size),
      seal: load_cached_font_entry(seal_path, size)
    }
  end

  @doc """
  Loads and caches a `Blendend.Text.Face` in `:persistent_term`.
  """
  @spec load_cached_face(String.t()) :: Blendend.Text.Face.t()
  def load_cached_face(path) do
    case :persistent_term.get({__MODULE__, :font_face, path}, nil) do
      nil ->
        loaded = Blendend.Text.Face.load!(path)
        :persistent_term.put({__MODULE__, :font_face, path}, loaded)
        loaded

      cached ->
        cached
    end
  end

  @doc """
  Loads and caches a `Blendend.Text.Face` in `:persistent_term` and creates a font handle at `size`.
  """
  @spec load_cached_font(String.t(), number()) :: Blendend.Text.font()
  def load_cached_font(path, size) do
    face = load_cached_face(path)
    Blendend.Text.Font.create!(face, size)
  end

  defp load_cached_font_entry(path, size) do
    face = load_cached_face(path)
    %{face: face, font: Blendend.Text.Font.create!(face, size)}
  end

  @doc """
  Splits a string into contiguous `{:han, segment}` and `{:latin, segment}` runs.
  When `fonts` is provided, Han graphemes unsupported by `fonts.han_face` are automatically
  routed to `{:han_fallback, segment}` when `fonts.han_fallback` is available.
  """
  @spec split_runs(String.t(), font_pair() | nil) :: [{modern_script(), String.t()}]
  def split_runs(string, fonts \\ nil)

  def split_runs("", _fonts), do: []

  def split_runs(string, fonts) when is_binary(string) do
    han_face = is_map(fonts) && Map.get(fonts, :han_face)
    has_fallback? = is_map(fonts) && not is_nil(Map.get(fonts, :han_fallback))

    string
    |> String.graphemes()
    |> Enum.chunk_by(&classify_grapheme(&1, han_face, has_fallback?))
    |> Enum.map(fn [first | _] = group ->
      {classify_grapheme(first, han_face, has_fallback?), IO.iodata_to_binary(group)}
    end)
  end

  @doc """
  Computes total horizontal advance width of `string` across its script runs using `font_pair`.
  """
  @spec measure_width(font_pair(), String.t()) :: float()
  def measure_width(fonts, string) when is_binary(string) do
    latin_family = Map.get(fonts, :latin_family, @latin_family)

    string
    |> split_runs(fonts)
    |> Enum.reduce(0.0, fn {script, segment}, acc ->
      font = resolve_run_font(fonts, script)
      shaped = normalize_segment(script, segment, latin_family)
      acc + segment_advance(font, shaped)
    end)
  end

  @doc """
  Draws mixed Han/Latin text onto the active `Blendend.Draw` canvas, switching between
  `fonts.han`, `fonts.han_fallback` (`LXGWWenKaiTC-Regular.ttf`), and `fonts.latin` per run and
  advancing the horizontal cursor accurately.
  """
  @spec draw_text(font_pair(), number(), number(), String.t(), keyword()) :: :ok
  def draw_text(fonts, x, y, string, opts \\ [])

  def draw_text(_fonts, _x, _y, "", _opts), do: :ok

  def draw_text(fonts, x, y, string, opts) when is_binary(string) do
    latin_family = Map.get(fonts, :latin_family, @latin_family)

    string
    |> split_runs(fonts)
    |> Enum.reduce(x * 1.0, fn {script, segment}, cursor_x ->
      font = resolve_run_font(fonts, script)
      shaped = normalize_segment(script, segment, latin_family)
      text(font, cursor_x, y, shaped, opts)
      cursor_x + segment_advance(font, shaped)
    end)

    :ok
  end

  defp resolve_run_font(fonts, :han_fallback),
    do: Map.get(fonts, :han_fallback) || Map.fetch!(fonts, :han)

  defp resolve_run_font(fonts, script), do: Map.fetch!(fonts, script)

  @doc """
  Wraps `string` into lines that fit within `max_width` pixels using `fonts`.

  Options:
    * `:max_lines` - maximum number of lines to return (default `3`). When truncated,
      the final line ends with `"…"`.
  """
  @spec wrap_text(font_pair(), String.t(), number(), keyword()) :: [String.t()]
  def wrap_text(fonts, string, max_width, opts \\ [])

  def wrap_text(_fonts, "", _max_width, _opts), do: []

  def wrap_text(fonts, string, max_width, opts)
      when is_binary(string) and is_number(max_width) and max_width > 0 do
    max_lines = Keyword.get(opts, :max_lines, 3)

    words =
      string
      |> String.trim()
      |> String.split(~r/\s+/, trim: true)

    lines = build_wrapped_lines(words, fonts, max_width)
    cap_lines(lines, max_lines, fonts, max_width)
  end

  defp build_wrapped_lines([], _fonts, _max_width), do: []

  defp build_wrapped_lines(words, fonts, max_width) do
    {lines, current} =
      Enum.reduce(words, {[], ""}, fn word, {acc, line} ->
        candidate = if line == "", do: word, else: line <> " " <> word

        if measure_width(fonts, candidate) <= max_width do
          {acc, candidate}
        else
          if line == "" do
            {chunks, tail} = split_long_word(word, fonts, max_width)
            {Enum.reverse(chunks) ++ acc, tail}
          else
            if measure_width(fonts, word) <= max_width do
              {[line | acc], word}
            else
              {chunks, tail} = split_long_word(word, fonts, max_width)
              {Enum.reverse(chunks) ++ [line | acc], tail}
            end
          end
        end
      end)

    final = if current == "", do: lines, else: [current | lines]
    Enum.reverse(final)
  end

  defp split_long_word(word, fonts, max_width) do
    {chunks, tail} =
      word
      |> String.graphemes()
      |> Enum.reduce({[], ""}, fn g, {acc, buf} ->
        candidate = buf <> g

        if buf != "" and measure_width(fonts, candidate) > max_width do
          {[buf | acc], g}
        else
          {acc, candidate}
        end
      end)

    {Enum.reverse(chunks), tail}
  end

  defp cap_lines(lines, max_lines, _fonts, _max_width)
       when not is_integer(max_lines) or max_lines <= 0 or length(lines) <= max_lines do
    lines
  end

  defp cap_lines(lines, max_lines, fonts, max_width) do
    {kept, [overflow | _]} = Enum.split(lines, max_lines - 1)
    truncated = fit_with_ellipsis(overflow, fonts, max_width)
    kept ++ [truncated]
  end

  defp fit_with_ellipsis(line, fonts, max_width) do
    ellipsis = "…"

    if measure_width(fonts, line <> ellipsis) <= max_width do
      line <> ellipsis
    else
      line
      |> String.graphemes()
      |> Enum.drop(-1)
      |> Enum.join()
      |> String.trim_trailing()
      |> case do
        "" -> ellipsis
        shorter -> fit_with_ellipsis(shorter, fonts, max_width)
      end
    end
  end

  # Maple Mono relies on decomposed combining marks for 3rd-tone / u-umlaut vowels,
  # whereas proportional families (Alegreya / Alegreya Sans) render precomposed NFC glyphs.
  defp normalize_segment(:latin, segment, "Maple Mono"), do: String.normalize(segment, :nfd)
  defp normalize_segment(:latin, segment, _family), do: segment
  defp normalize_segment(:han, segment, _family), do: segment
  defp normalize_segment(:han_fallback, segment, _family), do: segment

  defp classify_grapheme(<<cp::utf8>> = grapheme, han_face, has_fallback?) do
    if cp not in 0x2FF0..0x2FFF and Regex.match?(~r/\p{Han}/u, grapheme) do
      if (has_fallback? and han_face) && not Blendend.Text.Face.has_glyph?(han_face, grapheme) do
        :han_fallback
      else
        :han
      end
    else
      :latin
    end
  end

  defp classify_grapheme(_, _han_face, _has_fallback?), do: :latin

  defp segment_advance(font, segment) do
    case Blendend.Text.metrics(font, segment) do
      {:ok, %{"advance_x" => adv}} -> adv
      _ -> 0.0
    end
  end
end
