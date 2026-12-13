defmodule Fengmo.Cedict.Parser do
  @moduledoc """
  Parser for CC-CEDICT Chinese-English dictionary format.

  Example line:
  一 一 [yi1] /one/single/a (article)/as soon as/entire; whole; all; throughout/
  """

  @line_regex ~r/^(\S+)\s+(\S+)\s+\[([^\]]+)\]\s+\/(.+)\/\s*$/

  @vowel_map %{
    "a" => {"ā", "á", "ǎ", "à", "a"},
    "e" => {"ē", "é", "ě", "è", "e"},
    "i" => {"ī", "í", "ǐ", "ì", "i"},
    "o" => {"ō", "ó", "ǒ", "ò", "o"},
    "u" => {"ū", "ú", "ǔ", "ù", "u"},
    "ü" => {"ǖ", "ǘ", "ǚ", "ǜ", "ü"},
    "A" => {"Ā", "Á", "Ǎ", "À", "A"},
    "E" => {"Ē", "É", "Ě", "È", "E"},
    "I" => {"Ī", "Í", "Ǐ", "Ì", "I"},
    "O" => {"Ō", "Ó", "Ǒ", "Ò", "O"},
    "U" => {"Ū", "Ú", "Ǔ", "Ù", "U"},
    "Ü" => {"Ǖ", "Ǘ", "Ǚ", "Ǜ", "Ü"}
  }

  @doc """
  Parses a single line of CC-CEDICT data.

  Returns:
    - `{:ok, map}` when parsing succeeds.
    - `:skip` for comments (starting with `#`) and empty lines.
    - `{:error, reason}` when format is unrecognized.
  """
  @spec parse_line(String.t()) :: {:ok, map()} | :skip | {:error, term()}
  def parse_line(line) when is_binary(line) do
    trimmed = String.trim(line)

    cond do
      trimmed == "" ->
        :skip

      String.starts_with?(trimmed, "#") ->
        :skip

      true ->
        case Regex.run(@line_regex, trimmed) do
          [_, traditional, simplified, pinyin, defs_raw] ->
            definitions =
              defs_raw
              |> String.split("/", trim: true)
              |> Enum.map(&String.trim/1)
              |> Enum.reject(&(&1 == ""))

            {:ok,
             %{
               traditional: traditional,
               simplified: simplified,
               pinyin: pinyin,
               pinyin_marked: to_tone_marked_pinyin(pinyin),
               pinyin_plain: to_plain_pinyin(pinyin),
               definitions: definitions
             }}

          nil ->
            {:error, {:invalid_format, trimmed}}
        end
    end
  end

  @doc """
  Converts numbered pinyin (e.g. "yi1", "Zhong1 guo2", "lu:4")
  to tone-marked pinyin (e.g. "yī", "Zhōng guó", "lǜ").
  """
  @spec to_tone_marked_pinyin(String.t()) :: String.t()
  def to_tone_marked_pinyin(pinyin) when is_binary(pinyin) do
    pinyin
    |> String.split(" ")
    |> Enum.map(fn word ->
      word
      |> String.split("'")
      |> Enum.map(&convert_syllable/1)
      |> Enum.join("'")
    end)
    |> Enum.join(" ")
  end

  @doc """
  Converts pinyin to plain lowercase/uppercase letters without tone numbers or marks
  for fuzzy searches (e.g. "yi1" -> "yi", "Zhong1 guo2" -> "Zhong guo").
  """
  @spec to_plain_pinyin(String.t()) :: String.t()
  def to_plain_pinyin(pinyin) when is_binary(pinyin) do
    pinyin
    |> String.replace(~r/[1-5]/, "")
    |> String.replace("u:", "ü")
    |> String.replace("U:", "Ü")
    |> String.replace("v", "ü")
    |> String.replace("V", "Ü")
  end

  # Syllable tone mark placement rules
  defp convert_syllable(s) do
    s_norm =
      s
      |> String.replace("u:", "ü")
      |> String.replace("U:", "Ü")
      |> String.replace("v", "ü")
      |> String.replace("V", "Ü")

    case Regex.run(~r/^(.*?)(\d)$/, s_norm) do
      [_, base, tone_str] ->
        tone = String.to_integer(tone_str)
        apply_tone(base, tone)

      _ ->
        s_norm
    end
  end

  defp apply_tone(base, tone) when tone in 1..4 do
    cond do
      base =~ ~r/[aA]/ ->
        replace_first_vowel(base, ["a", "A"], tone)

      base =~ ~r/[eE]/ ->
        replace_first_vowel(base, ["e", "E"], tone)

      base =~ ~r/[oO][uU]/ ->
        replace_first_vowel(base, ["o", "O"], tone)

      true ->
        replace_last_vowel(base, ["i", "o", "u", "ü", "I", "O", "U", "Ü"], tone)
    end
  end

  defp apply_tone(base, _tone), do: base

  defp replace_first_vowel(base, targets, tone) do
    chars = String.graphemes(base)
    idx = Enum.find_index(chars, &(&1 in targets))

    if idx do
      List.update_at(chars, idx, fn ch -> elem(@vowel_map[ch], tone - 1) end)
      |> Enum.join()
    else
      base
    end
  end

  defp replace_last_vowel(base, targets, tone) do
    chars = String.graphemes(base)

    idx =
      chars
      |> Enum.with_index()
      |> Enum.filter(fn {ch, _i} -> ch in targets end)
      |> List.last()
      |> case do
        {_, i} -> i
        nil -> nil
      end

    if idx do
      List.update_at(chars, idx, fn ch -> elem(@vowel_map[ch], tone - 1) end)
      |> Enum.join()
    else
      base
    end
  end
end
