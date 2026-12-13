# lib/mix/tasks/import_graphics.ex
defmodule Mix.Tasks.ImportGraphics do
  use Mix.Task
  alias Fengmo.Repo

  @shortdoc "Merges SVG stroke paths from Make Me a Hanzi graphics.txt into characters"

  # 450 rows * 2 params = 900 bind variables (safe for all SQLite builds)
  @batch_size 450

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")

    file_path = "priv/hanzi/graphics.txt"

    unless File.exists?(file_path) do
      Mix.raise("graphics.txt not found at #{file_path}. Pass the path as an argument.")
    end

    {:ok, total_updated} =
      Repo.transaction(fn ->
        file_path
        |> File.stream!()
        |> Stream.map(&String.trim/1)
        |> Stream.reject(&(&1 == ""))
        |> Stream.map(&parse_line/1)
        |> Stream.chunk_every(@batch_size)
        |> Enum.reduce(0, fn batch, acc ->
          placeholders =
            batch
            |> Enum.with_index(1)
            |> Enum.map_join(", ", fn {_row, idx} ->
              p1 = idx * 2 - 1
              p2 = idx * 2
              "(?#{p1}, ?#{p2})"
            end)

          params = Enum.flat_map(batch, fn {g, s} -> [g, s] end)

          sql = """
          UPDATE characters AS c
          SET strokes = v.column2
          FROM (VALUES #{placeholders}) AS v
          WHERE c.glyph = v.column1;
          """

          %{num_rows: count} = Repo.query!(sql, params)
          acc + count
        end)
      end)

    Mix.shell().info("Updated #{total_updated} characters with stroke paths.")
  end

  defp parse_line(line) do
    %{
      "character" => glyph,
      "strokes" => strokes
    } = JSON.decode!(line)

    {glyph, JSON.encode!(strokes)}
  end
end
