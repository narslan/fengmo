defmodule Mix.Tasks.ImportCedict do
  @moduledoc """
  Imports Chinese-English dictionary entries from CC-CEDICT into PostgreSQL.

  ## Usage

      $ mix import_cedict [options]

  ## Options

      * `--file` - path to CC-CEDICT file (defaults to priv/hanzi/cedict_1_0_ts_utf-8_mdbg.txt)
      * `--truncate` - clears dictionary_entries table before importing
      * `--batch-size` - number of entries per database insert (default 2000)

  ## Examples

      $ mix import_cedict
      $ mix import_cedict --truncate
      $ mix import_cedict --file path/to/cedict.txt --batch-size 1000
  """
  @shortdoc "Imports CC-CEDICT dictionary data into PostgreSQL"

  use Mix.Task

  alias Fengmo.Cedict.Parser
  alias Fengmo.DictionaryEntry
  alias Fengmo.Repo

  @default_app_path "priv/hanzi/cedict_1_0_ts_utf-8_mdbg.txt"
  @default_batch_size 2000

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    {opts, _positional, _} =
      OptionParser.parse(args,
        switches: [
          file: :string,
          truncate: :boolean,
          batch_size: :integer
        ],
        aliases: [
          f: :file,
          t: :truncate,
          b: :batch_size
        ]
      )

    file_path = @default_app_path
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)

    unless File.exists?(file_path) do
      Mix.raise("CEDICT file not found at: #{file_path}")
    end

    Mix.shell().info([:bright, :cyan, "Starting CEDICT import from: ", :reset, file_path])

    if opts[:truncate] do
      Mix.shell().info("Truncating existing dictionary_entries...")
      Repo.delete_all(DictionaryEntry)
    end

    start_time = System.monotonic_time()

    {total_imported, skipped_lines} =
      file_path
      |> File.stream!([:trim_bom, encoding: :utf8])
      |> Stream.map(&Parser.parse_line/1)
      |> Enum.reduce({0, 0, []}, fn
        {:ok, entry}, {imported, skipped, batch} ->
          new_batch = [entry | batch]

          if length(new_batch) >= batch_size do
            Repo.insert_all(DictionaryEntry, Enum.reverse(new_batch))
            new_imported = imported + length(new_batch)

            if rem(new_imported, 10_000) < batch_size do
              Mix.shell().info("  Imported #{new_imported} entries...")
            end

            {new_imported, skipped, []}
          else
            {imported, skipped, new_batch}
          end

        :skip, {imported, skipped, batch} ->
          {imported, skipped + 1, batch}

        {:error, reason}, {imported, skipped, batch} ->
          Mix.shell().error("  Parse warning: #{inspect(reason)}")
          {imported, skipped + 1, batch}
      end)
      |> flush_remaining_batch()

    elapsed_ms =
      System.monotonic_time()
      |> Kernel.-(start_time)
      |> System.convert_time_unit(:native, :millisecond)

    elapsed_sec = Float.round(elapsed_ms / 1000, 2)

    Mix.shell().info([
      :bright,
      :green,
      "Successfully imported #{total_imported} CEDICT entries in #{elapsed_sec}s! (Skipped/comment lines: #{skipped_lines})",
      :reset
    ])
  end

  defp flush_remaining_batch({imported, skipped, []}), do: {imported, skipped}

  defp flush_remaining_batch({imported, skipped, remaining_batch}) do
    Repo.insert_all(DictionaryEntry, Enum.reverse(remaining_batch))
    {imported + length(remaining_batch), skipped}
  end
end
