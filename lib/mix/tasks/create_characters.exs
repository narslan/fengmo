defmodule Mix.Tasks.CreateCharacters do
  @moduledoc """
  Fills up the database with characters, definitions, and etymology from MakeMeHanzi.

  ## Usage

      $ mix create_characters [options]

  ## Options

      * `--file` - path to dictionary.txt file (defaults to priv/hanzi/dictionary.txt)
      * `--truncate` - clears characters table before importing
      * `--batch-size` - number of characters per database insert (default 1000)

  ## Examples

      $ mix create_characters
      $ mix create_characters --truncate
      $ mix create_characters --file path/to/dictionary.txt
  """
  @shortdoc "Imports MakeMeHanzi character data into PostgreSQL"

  use Mix.Task

  alias Fengmo.Dictionary.Character
  alias Fengmo.Repo

  @default_app_path "priv/hanzi/dictionary.txt"
  @default_batch_size 1000

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    {opts, positional, _} =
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

    file_path = default_app_path
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)

    unless File.exists?(file_path) do
      Mix.raise("Characters dictionary file not found at: #{file_path}")
    end

    Mix.shell().info([:bright, :cyan, "Starting characters import from: ", :reset, file_path])

    if opts[:truncate] do
      Mix.shell().info("Truncating existing characters...")
      Repo.delete_all(Character)
    end

    start_time = System.monotonic_time()

    {total_imported, skipped_lines} =
      file_path
      |> File.stream!([:trim_bom, encoding: :utf8])
      |> Stream.map(&String.trim/1)
      |> Stream.reject(&(&1 == ""))
      |> Enum.reduce({0, 0, []}, fn line, {imported, skipped, batch} ->
        case parse_character_line(line) do
          {:ok, entry} ->
            new_batch = [entry | batch]

            if length(new_batch) >= batch_size do
              insert_character_batch(new_batch)
              new_imported = imported + length(new_batch)

              if rem(new_imported, 5000) < batch_size do
                Mix.shell().info("  Imported #{new_imported} characters...")
              end

              {new_imported, skipped, []}
            else
              {imported, skipped, new_batch}
            end

          {:error, reason} ->
            Mix.shell().error("  Parse warning: #{inspect(reason)}")
            {imported, skipped + 1, batch}
        end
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
      "Successfully imported #{total_imported} characters in #{elapsed_sec}s! (Skipped lines: #{skipped_lines})",
      :reset
    ])
  end

  defp parse_character_line(line) do
    case JSON.decode(line) do
      {:ok, res} ->
        glyph = res["character"]

        if is_binary(glyph) and glyph != "" do
          pinyin =
            case res["pinyin"] do
              [first | _] -> first
              p when is_binary(p) -> p
              _ -> nil
            end

          radicals =
            case res["radical"] do
              r when is_binary(r) and r != "" -> [r]
              _ -> []
            end

          entry = %{
            glyph: glyph,
            pinyin: pinyin,
            decomposition_pattern: res["decomposition"],
            etymology: format_etymology(res["etymology"]),
            definition: res["definition"],
            radicals: radicals
          }

          {:ok, entry}
        else
          {:error, {:missing_glyph, res}}
        end

      {:error, reason} ->
        {:error, {:json_error, reason, line}}
    end
  end

  @doc """
  Formats etymology field into human-readable description.
  """
  def format_etymology(nil), do: nil
  def format_etymology(etym) when is_binary(etym), do: etym

  def format_etymology(etym) when is_map(etym) do
    type = etym["type"]

    priority_keys = ["phonetic", "semantic", "hint"]
    other_keys = Map.keys(etym) -- ["type" | priority_keys]
    all_detail_keys = priority_keys ++ other_keys

    details =
      for key <- all_detail_keys,
          val = etym[key],
          val != nil and val != "" do
        "#{key}: #{val}"
      end

    cond do
      type && details != [] ->
        "#{type} (#{Enum.join(details, ", ")})"

      type ->
        to_string(type)

      details != [] ->
        Enum.join(details, ", ")

      true ->
        case JSON.encode!(etym) do
          "{}" -> nil
          str -> str
        end
    end
  end

  def format_etymology(_), do: nil

  defp insert_character_batch(batch) do
    Repo.insert_all(
      Character,
      Enum.reverse(batch),
      on_conflict:
        {:replace, [:pinyin, :decomposition_pattern, :etymology, :radicals, :definition]},
      conflict_target: :glyph
    )
  end

  defp flush_remaining_batch({imported, skipped, []}), do: {imported, skipped}

  defp flush_remaining_batch({imported, skipped, remaining_batch}) do
    insert_character_batch(remaining_batch)
    {imported + length(remaining_batch), skipped}
  end
end
