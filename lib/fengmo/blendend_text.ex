defmodule Fengmo.BlendendText do
  @moduledoc """
  Script-aware text rendering and font resolution for Blend2D canvases.

  Renders Han (Chinese) characters using `FandolKai` and Latin/symbol/numeric runs
  using `Firamononerdfontpropo`, caching loaded `Blendend.Text.Face` resources in
  `:persistent_term`.
  """

  use Blendend.Draw

  @han_family "Fandol Kai"
  @latin_family "Maple Mono"
  @oracle_family "Culture Jiaguwen"
  @bronze_family "Culture Jinwen"
  @seal_family "Culture Xiaozhuan"
  @type modern_script :: :han | :latin
  @type ancient_script :: :oracle | :bronze | :seal
  @type font_pair :: %{han: Blendend.Text.font(), latin: Blendend.Text.font()}
  @type ancient_entry :: %{font: Blendend.Text.font(), face: Blendend.Text.Face.t()}
  @type fonts_ancient :: %{
          oracle: ancient_entry(),
          bronze: ancient_entry(),
          seal: ancient_entry()
        }

  @doc """
  Builds a pair of `Blendend.Text.Font` handles (`%{han: ..., latin: ...}`) at `size`.

  Options:
    * `:han_style` - style for FandolKai (default `"Regular"`)
    * `:latin_style` - style for MapleMono (default `"Regular"`)
  """
  @spec font_pair(number(), keyword()) :: font_pair()
  def font_pair(size, opts \\ []) do
    han_style = Keyword.get(opts, :han_style, "Regular")
    latin_style = Keyword.get(opts, :latin_style, "Regular")

    {:ok, %{path: han_path}} = BlendendFont.fetch(@han_family, han_style)
    {:ok, %{path: latin_path}} = BlendendFont.fetch(@latin_family, latin_style)

    %{
      han: load_cached_font(han_path, size),
      latin: load_cached_font(latin_path, size)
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
  """
  @spec split_runs(String.t()) :: [{modern_script(), String.t()}]
  def split_runs(""), do: []

  def split_runs(string) when is_binary(string) do
    string
    |> String.graphemes()
    |> Enum.chunk_by(&classify_grapheme/1)
    |> Enum.map(fn [first | _] = group ->
      {classify_grapheme(first), IO.iodata_to_binary(group)}
    end)
  end

  @doc """
  Computes total horizontal advance width of `string` across its script runs using `font_pair`.
  """
  @spec measure_width(font_pair(), String.t()) :: float()
  def measure_width(fonts, string) when is_binary(string) do
    string
    |> split_runs()
    |> Enum.reduce(0.0, fn {script, segment}, acc ->
      font = Map.fetch!(fonts, script)
      shaped = normalize_segment(script, segment)
      acc + segment_advance(font, shaped)
    end)
  end

  @doc """
  Draws mixed Han/Latin text onto the active `Blendend.Draw` canvas, switching between
  `fonts.han` and `fonts.latin` per run and advancing the horizontal cursor accurately.
  """
  @spec draw_text(font_pair(), number(), number(), String.t(), keyword()) :: :ok
  def draw_text(fonts, x, y, string, opts \\ [])

  def draw_text(_fonts, _x, _y, "", _opts), do: :ok

  def draw_text(fonts, x, y, string, opts) when is_binary(string) do
    string
    |> split_runs()
    |> Enum.reduce(x * 1.0, fn {script, segment}, cursor_x ->
      font = Map.fetch!(fonts, script)
      shaped = normalize_segment(script, segment)
      text(font, cursor_x, y, shaped, opts)
      cursor_x + segment_advance(font, shaped)
    end)

    :ok
  end

  # Mono Font relies on decomposed combining marks for 3rd-tone / u-umlaut vowels
  defp normalize_segment(:latin, segment), do: String.normalize(segment, :nfd)
  defp normalize_segment(:han, segment), do: segment

  defp classify_grapheme(<<cp::utf8>> = grapheme) do
    if cp not in 0x2FF0..0x2FFF and Regex.match?(~r/\p{Han}/u, grapheme) do
      :han
    else
      :latin
    end
  end

  defp classify_grapheme(_), do: :latin

  defp segment_advance(font, segment) do
    case Blendend.Text.metrics(font, segment) do
      {:ok, %{"advance_x" => adv}} -> adv
      _ -> 0.0
    end
  end
end
