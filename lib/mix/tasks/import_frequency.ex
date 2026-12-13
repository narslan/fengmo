defmodule Mix.Tasks.ImportFrequency do
  use Mix.Task
  import Ecto.Query
  alias Fengmo.DictionaryEntry
  alias Fengmo.Repo

  @shortdoc "Populates frequency ranks for single characters and composite scores for multi-character words"

  @unranked_penalty 10_000

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")

    file_path = "priv/hanzi/frequency.txt"

    unless File.exists?(file_path) do
      Mix.raise("Frequency file not found at #{file_path}")
    end

    rank_map =
      file_path
      |> File.stream!()
      |> Stream.map(&String.trim/1)
      |> Stream.reject(&(&1 == ""))
      |> Stream.with_index(1)
      |> Map.new()

    entries =
      Repo.all(
        from(e in DictionaryEntry,
          select: {e.id, e.simplified, e.traditional}
        )
      )

    updates =
      entries
      |> Enum.reduce([], fn {id, simp, trad}, acc ->
        case compute_score(simp, trad, rank_map) do
          nil -> acc
          score -> [{id, score} | acc]
        end
      end)

    # 450 rows * 2 params = 900 bind variables per query (safe for all SQLite builds)
    total_updated =
      Repo.transaction(fn ->
        updates
        |> Enum.chunk_every(450)
        |> Enum.reduce(0, fn chunk, acc ->
          placeholders =
            chunk
            |> Enum.with_index(1)
            |> Enum.map_join(", ", fn {_pair, idx} ->
              p1 = idx * 2 - 1
              p2 = idx * 2
              "(?#{p1}, ?#{p2})"
            end)

          params = Enum.flat_map(chunk, fn {id, score} -> [id, score] end)

          sql = """
          UPDATE dictionary_entries AS d
          SET frequency = v.column2
          FROM (VALUES #{placeholders}) AS v
          WHERE d.id = v.column1;
          """

          %{num_rows: count} = Repo.query!(sql, params)
          acc + count
        end)
      end)
      |> elem(1)

    Mix.shell().info("Updated frequency scores for #{total_updated} dictionary entries.")
  end

  defp compute_score(simplified, traditional, rank_map) do
    simp_score = word_score(simplified, rank_map)
    trad_score = word_score(traditional, rank_map)

    case {simp_score, trad_score} do
      {nil, nil} -> nil
      {s, nil} -> s
      {nil, t} -> t
      {s, t} -> min(s, t)
    end
  end

  defp word_score(word, rank_map) do
    graphemes = String.graphemes(word)
    ranks = Enum.map(graphemes, &Map.get(rank_map, &1))

    if Enum.all?(ranks, &is_nil/1) do
      nil
    else
      normalized_ranks = Enum.map(ranks, &(&1 || @unranked_penalty))
      max_rank = Enum.max(normalized_ranks)
      sum_rank = Enum.sum(normalized_ranks)

      # Bottleneck by rarest character, break ties by total frequency of all characters
      max_rank * 10_000 + sum_rank
    end
  end
end
