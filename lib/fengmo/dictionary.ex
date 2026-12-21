defmodule Fengmo.Dictionary do
  @moduledoc """
  Context module for querying Chinese dictionary entries and character details.
  """

  import Ecto.Query
  alias Fengmo.Character
  alias Fengmo.DictionaryEntry
  alias Fengmo.Dictionary.AudioEntry
  alias Fengmo.Repo

  @doc """
  Searches dictionary entries matching a query string.
  Matches simplified Chinese, traditional Chinese, pinyin, or English definitions.
  """
  @spec search_entries(String.t(), integer()) :: [DictionaryEntry.t()]
  def search_entries(query, limit \\ 30)

  def search_entries("", _limit), do: []

  def search_entries(query, limit) when is_binary(query) and limit > 0 do
    q = String.trim(query)

    cond do
      q == "" -> []
      Regex.match?(~r/\p{Han}/u, q) -> search_chinese(q, limit)
      true -> search_latin(q, limit)
    end
  end

  defp search_chinese(q, limit) do
    prefix = "#{q}%"
    contains = "%#{q}%"

    query_schema =
      from(e in DictionaryEntry,
        where:
          e.simplified == ^q or
            e.traditional == ^q or
            like(e.simplified, ^prefix) or
            like(e.traditional, ^prefix) or
            like(e.simplified, ^contains) or
            like(e.traditional, ^contains),
        order_by: [
          # 1. Exact headword -> Starts with query -> Contains query anywhere
          asc:
            fragment(
              "CASE WHEN ? = ? OR ? = ? THEN 0 WHEN ? LIKE ? OR ? LIKE ? THEN 1 ELSE 2 END",
              e.simplified,
              ^q,
              e.traditional,
              ^q,
              e.simplified,
              ^prefix,
              e.traditional,
              ^prefix
            ),
          # 2. Push capitalized proper nouns down (GLOB is case-sensitive in SQLite)
          asc: fragment("CASE WHEN ? GLOB '[A-Z]*' THEN 1 ELSE 0 END", e.pinyin),
          # 3. Shorter headwords first (1-char -> 2-char -> 3+ char)
          asc: fragment("length(?)", e.simplified),
          # 4. Single chars by exact frequency; compounds by 1,000-rank tiers
          asc_nulls_last:
            fragment(
              "CASE WHEN length(?) = 1 THEN ? ELSE (? / 10000000) END",
              e.simplified,
              e.frequency,
              e.frequency
            ),
          # 5. Richer definitions first within the same frequency tier
          desc: fragment("coalesce(json_array_length(?), 0)", e.definitions),
          # 6. Tie-breakers
          asc_nulls_last: e.frequency,
          asc: e.simplified
        ],
        limit: ^limit
      )

    Repo.all(query_schema)
  end

  defp search_latin(q, limit) do
    q_lower = String.downcase(q)
    compact_q = String.replace(q_lower, ~r/\s+/, "")
    prefix = "#{q_lower}%"
    compact_prefix = "#{compact_q}%"
    fts_query = build_fts_query(q_lower)

    fts_clause =
      if fts_query do
        dynamic(
          [e],
          fragment(
            "id IN (SELECT rowid FROM dictionary_entries_fts WHERE dictionary_entries_fts MATCH ?)",
            ^fts_query
          )
        )
      else
        dynamic([e], like(e.definitions, ^"%#{q_lower}%"))
      end

    base_where =
      dynamic(
        [e],
        e.pinyin == ^q or
          e.pinyin_plain == ^q_lower or
          e.pinyin_marked == ^q_lower or
          e.pinyin_compact == ^compact_q or
          like(e.pinyin_compact, ^compact_prefix) or
          like(e.pinyin_plain, ^prefix)
      )

    query_schema =
      from(e in DictionaryEntry,
        where: ^dynamic([e], ^base_where or ^fts_clause),
        order_by: [
          # 1. Exact pinyin (spaced or compact) -> Pinyin prefix -> English FTS5 match
          asc:
            fragment(
              "CASE WHEN ? = ? OR ? = ? OR ? = ? THEN 0 WHEN ? LIKE ? OR ? LIKE ? THEN 1 ELSE 2 END",
              e.pinyin,
              ^q,
              e.pinyin_plain,
              ^q_lower,
              e.pinyin_compact,
              ^compact_q,
              e.pinyin_compact,
              ^compact_prefix,
              e.pinyin_plain,
              ^prefix
            ),
          # 2. Push capitalized proper nouns down
          asc: fragment("CASE WHEN ? GLOB '[A-Z]*' THEN 1 ELSE 0 END", e.pinyin),
          # 3. Shorter headwords first
          asc: fragment("length(?)", e.simplified),
          # 4. Single chars by exact frequency; compounds by 1,000-rank tiers
          asc_nulls_last:
            fragment(
              "CASE WHEN length(?) = 1 THEN ? ELSE (? / 10000000) END",
              e.simplified,
              e.frequency,
              e.frequency
            ),
          # 5. Richer definitions first
          desc: fragment("coalesce(json_array_length(?), 0)", e.definitions),
          # 6. Tie-breakers
          asc_nulls_last: e.frequency,
          asc: e.simplified
        ],
        limit: ^limit
      )

    Repo.all(query_schema)
  end

  # Tokenizes input into safe FTS5 quoted terms with prefix matching on the last token.
  # Example: "oracle bone" -> "\"oracle\" \"bone\"*"
  defp build_fts_query(q) do
    tokens =
      q
      |> String.split(~r/[^\p{L}\p{N}]+/u, trim: true)

    case tokens do
      [] ->
        nil

      [single] ->
        ~s("#{single}"*)

      many ->
        {init, [last]} = Enum.split(many, -1)
        quoted_init = Enum.map_join(init, " ", &~s("#{&1}"))
        ~s(#{quoted_init} "#{last}"*)
    end
  end

  @doc """
  Gets character metadata (radicals, decomposition pattern, etymology) from the characters table.
  """
  @spec get_character(String.t()) :: Character.t() | nil
  def get_character(glyph) when is_binary(glyph) do
    Repo.get_by(Character, glyph: glyph)
  end

  @doc """
  Extracts unique Han radical/component graphemes from an IDS decomposition pattern.
  Filters out Ideographic Description Characters (U+2FF0..U+2FFF), placeholders (`？`, `?`),
  and whitespace while preserving first-seen order.
  """
  @spec extract_decomposition_components(String.t() | nil) :: [String.t()]
  def extract_decomposition_components(nil), do: []

  def extract_decomposition_components(pattern) when is_binary(pattern) do
    pattern
    |> String.graphemes()
    |> Enum.filter(&component_grapheme?/1)
    |> Enum.uniq()
  end

  defp component_grapheme?(<<cp::utf8>> = grapheme) do
    cp not in 0x2FF0..0x2FFF and
      grapheme not in ["？", "?"] and
      Regex.match?(~r/\p{Han}/u, grapheme)
  end

  defp component_grapheme?(_), do: false

  @doc """
  Loads database metadata (definition, pinyin, strokes) for each radical or component
  extracted from a character's `decomposition_pattern`.
  Falls back to CEDICT `DictionaryEntry` definitions when `Character.definition` is absent.
  """
  @spec get_decomposition_components(Character.t() | map() | nil) :: [map()]
  def get_decomposition_components(nil), do: []

  def get_decomposition_components(%{decomposition_pattern: pattern} = char_info) do
    self_glyph = Map.get(char_info, :glyph)
    radicals = Map.get(char_info, :radicals) || []

    component_glyphs =
      pattern
      |> extract_decomposition_components()
      |> Enum.reject(&(&1 == self_glyph))

    load_component_records(component_glyphs, radicals)
  end

  def get_decomposition_components(_), do: []

  defp load_component_records([], _radicals), do: []

  defp load_component_records(glyphs, radicals) do
    chars_by_glyph =
      from(c in Character, where: c.glyph in ^glyphs)
      |> Repo.all()
      |> Map.new(&{&1.glyph, &1})

    missing_def_glyphs =
      Enum.filter(glyphs, fn g ->
        case Map.get(chars_by_glyph, g) do
          %{definition: def_str} when is_binary(def_str) and def_str != "" -> false
          _ -> true
        end
      end)

    entries_by_glyph = load_fallback_entries(missing_def_glyphs)

    Enum.map(glyphs, fn glyph ->
      char = Map.get(chars_by_glyph, glyph)
      fallback_entry = Map.get(entries_by_glyph, glyph)

      definition =
        case char && char.definition do
          d when is_binary(d) and d != "" ->
            d

          _ ->
            if fallback_entry && fallback_entry.definitions != [] do
              Enum.join(fallback_entry.definitions, "; ")
            end
        end

      pinyin =
        case char && char.pinyin do
          p when is_binary(p) and p != "" -> p
          _ -> fallback_entry && (fallback_entry.pinyin_marked || fallback_entry.pinyin)
        end

      %{
        glyph: glyph,
        pinyin: pinyin,
        definition: definition,
        strokes: (char && char.strokes) || [],
        is_radical?: glyph in radicals
      }
    end)
  end

  defp load_fallback_entries([]), do: %{}

  defp load_fallback_entries(glyphs) do
    from(e in DictionaryEntry,
      where: e.simplified in ^glyphs or e.traditional in ^glyphs,
      order_by: [asc_nulls_last: e.frequency]
    )
    |> Repo.all()
    |> Enum.reduce(%{}, fn entry, acc ->
      acc
      |> maybe_put_entry(entry.simplified, glyphs, entry)
      |> maybe_put_entry(entry.traditional, glyphs, entry)
    end)
  end

  @doc """
  Builds a multi-syllabic breakdown for Chinese phrases (2+ Han characters), pairing each
  character with its contextual pinyin (from CEDICT if matched as a phrase, or per-character
  fallback), Mandarin tone number, and unique character records for inspection.
  Returns `nil` if the query contains fewer than 2 Han characters.
  """
  @spec get_phrase_breakdown(String.t() | nil) :: map() | nil
  def get_phrase_breakdown(nil), do: nil

  def get_phrase_breakdown(query) when is_binary(query) do
    trimmed = String.trim(query)

    graphemes =
      trimmed
      |> String.graphemes()
      |> Enum.filter(&component_grapheme?/1)

    if length(graphemes) < 2 do
      nil
    else
      unique_records = load_component_records(Enum.uniq(graphemes), [])
      records_by_glyph = Map.new(unique_records, &{&1.glyph, &1})
      exact_entry = find_exact_phrase_entry(trimmed)

      {marked_tokens, numbered_tokens} =
        extract_aligned_pinyin_tokens(exact_entry, length(graphemes))

      syllables =
        graphemes
        |> Enum.with_index()
        |> Enum.map(fn {glyph, idx} ->
          rec = Map.get(records_by_glyph, glyph, %{pinyin: nil, definition: nil, strokes: []})
          marked = Enum.at(marked_tokens, idx) || rec.pinyin
          numbered = Enum.at(numbered_tokens, idx)

          %{
            glyph: glyph,
            pinyin: marked,
            tone: extract_pinyin_tone(numbered, marked),
            definition: rec.definition,
            strokes: rec.strokes
          }
        end)

      definition =
        case exact_entry do
          %{definitions: [_ | _] = defs} -> Enum.join(defs, "; ")
          _ -> nil
        end

      %{
        phrase: trimmed,
        syllables: syllables,
        unique_characters: unique_records,
        definition: definition
      }
    end
  end

  defp find_exact_phrase_entry(phrase) do
    from(e in DictionaryEntry,
      where: e.simplified == ^phrase or e.traditional == ^phrase,
      order_by: [asc_nulls_last: e.frequency],
      limit: 1
    )
    |> Repo.one()
  end

  defp extract_aligned_pinyin_tokens(nil, _count), do: {[], []}

  defp extract_aligned_pinyin_tokens(entry, expected_count) do
    marked =
      case entry.pinyin_marked do
        p when is_binary(p) and p != "" -> String.split(p, ~r/[\s']+/, trim: true)
        _ -> []
      end

    numbered =
      case entry.pinyin do
        p when is_binary(p) and p != "" -> String.split(p, ~r/[\s']+/, trim: true)
        _ -> []
      end

    aligned_marked = if length(marked) == expected_count, do: marked, else: []
    aligned_numbered = if length(numbered) == expected_count, do: numbered, else: []
    {aligned_marked, aligned_numbered}
  end

  @doc """
  Extracts Mandarin tone number (`1..5`) from numbered or tone-marked pinyin.
  """
  @spec extract_pinyin_tone(String.t() | nil, String.t() | nil) :: integer() | nil
  def extract_pinyin_tone(numbered, marked \\ nil)

  def extract_pinyin_tone(numbered, marked) when is_binary(numbered) do
    case Regex.run(~r/([1-5])$/, String.trim(numbered)) do
      [_, digit] -> String.to_integer(digit)
      _ -> tone_from_marked(marked)
    end
  end

  def extract_pinyin_tone(_, marked), do: tone_from_marked(marked)

  defp tone_from_marked(nil), do: nil

  defp tone_from_marked(marked) when is_binary(marked) do
    cond do
      Regex.match?(~r/[āēīōūǖĀĒĪŌŪǕ]/u, marked) -> 1
      Regex.match?(~r/[áéíóúǘÁÉÍÓÚǗ]/u, marked) -> 2
      Regex.match?(~r/[ǎěǐǒǔǚǍĚǏǑǓǙ]/u, marked) -> 3
      Regex.match?(~r/[àèìòùǜÀÈÌÒÙǛ]/u, marked) -> 4
      true -> 5
    end
  end

  defp maybe_put_entry(acc, key, target_glyphs, entry) do
    if key in target_glyphs and not Map.has_key?(acc, key) do
      Map.put(acc, key, entry)
    else
      acc
    end
  end

  @doc """
  Gets CEDICT dictionary entries where the headword matches the character or word.
  """
  @spec get_entries_for_character(String.t()) :: [DictionaryEntry.t()]
  def get_entries_for_character(glyph) when is_binary(glyph) do
    query =
      from(e in DictionaryEntry,
        where: e.simplified == ^glyph or e.traditional == ^glyph,
        order_by: [asc: e.pinyin]
      )

    Repo.all(query)
  end

  @doc """
  Gets common compounds and words that contain the given character.
  """
  @spec get_compounds_containing(String.t(), integer()) :: [DictionaryEntry.t()]
  def get_compounds_containing(glyph, limit \\ 20) when is_binary(glyph) and limit > 0 do
    contains_pattern = "%#{glyph}%"
    prefix_pattern = "#{glyph}%"

    query =
      from(e in DictionaryEntry,
        where:
          (like(e.simplified, ^contains_pattern) or like(e.traditional, ^contains_pattern)) and
            e.simplified != ^glyph and e.traditional != ^glyph,
        order_by: [
          # 1. Push capitalized proper nouns (place/person names like Xi3 de2) down
          asc: fragment("CASE WHEN ? GLOB '[A-Z]*' THEN 1 ELSE 0 END", e.pinyin),
          # 2. Prefer words starting with the character (喜X before X喜)
          asc:
            fragment(
              "CASE WHEN ? LIKE ? OR ? LIKE ? THEN 0 ELSE 1 END",
              e.simplified,
              ^prefix_pattern,
              e.traditional,
              ^prefix_pattern
            ),
          # 3. Prefer 2-character compounds over 3+ character idioms
          asc: fragment("length(?)", e.simplified),
          # 4. Group character frequency into broad tiers (each tier = 1,000 ranks)
          #    so rank 366 (喜) and rank 723 (欢) sit in the same common tier
          asc_nulls_last: fragment("(? / 10000000)", e.frequency),
          # 5. Within the same frequency tier, rank words with more definitions higher
          desc: fragment("coalesce(json_array_length(?), 0)", e.definitions),
          # 6. Tie-break by exact frequency score
          asc_nulls_last: e.frequency,
          asc: e.simplified
        ],
        limit: ^limit
      )

    Repo.all(query)
  end

  @doc """
  Returns deduplicated candidate glyphs starting with `glyph`, followed by any
  Traditional variants found in `dictionary_entries` ordered by frequency.
  Simplified character (like "凤" or "钟") returns a deduplicated candidate list
  like ["凤", "鳳"] or ["钟", "鍾", "鐘"] ordered by frequency.
  """
  @spec glyph_candidates(String.t()) :: [String.t()]
  def glyph_candidates(glyph) when is_binary(glyph) do
    trimmed = String.trim(glyph)

    if trimmed == "" do
      []
    else
      trad_variants =
        from(e in DictionaryEntry,
          where: e.simplified == ^trimmed and e.traditional != ^trimmed,
          order_by: [asc_nulls_last: e.frequency],
          select: e.traditional
        )
        |> Repo.all()

      Enum.uniq([trimmed | trad_variants])
    end
  end

  @spec list_audio_for_term(String.t()) :: [AudioEntry.t()]
  def list_audio_for_term(term) when is_binary(term) do
    trimmed = String.trim(term)

    if trimmed == "" do
      []
    else
      from(a in AudioEntry,
        where: a.term == ^trimmed,
        order_by: [asc: a.source]
      )
      |> Repo.all()
    end
  end

  @spec list_audio_for_terms([String.t()]) :: %{String.t() => [AudioEntry.t()]}
  def list_audio_for_terms(terms) when is_list(terms) do
    clean_terms =
      terms
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))
      |> Enum.uniq()

    if clean_terms == [] do
      %{}
    else
      from(a in AudioEntry,
        where: a.term in ^clean_terms,
        order_by: [asc: a.source]
      )
      |> Repo.all()
      |> Enum.group_by(& &1.term)
    end
  end
end
