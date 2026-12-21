defmodule Mix.Tasks.Fengmo.IndexAudio do
  @shortdoc "Fetches audio-cmn HSK audio files (shallow clone) and indexes them into SQLite"

  @moduledoc """
  Clones `https://github.com/hugolpz/audio-cmn` with `--depth=1` and sparse checkout
  for `64k/hsk` into `priv/sounds/audio-cmn`, then upserts all `cmn-<term>.mp3`
  recordings into the `audio_entries` SQLite table.

      mix fengmo.index_audio
      mix fengmo.index_audio --skip-fetch
      mix fengmo.index_audio --force-fetch
  """

  use Mix.Task

  alias Fengmo.Dictionary.AudioEntry
  alias Fengmo.Repo

  @repo_url "https://github.com/hugolpz/audio-cmn.git"
  @source_name "audio-cmn"
  @speaker_name "Yue Tan"
  @quality "64k"
  @subpath "64k/hsk"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args, switches: [skip_fetch: :boolean, force_fetch: :boolean])

    Mix.Task.run("app.start")

    sounds_root = Path.expand("priv/sounds", File.cwd!())
    repo_dir = Path.join(sounds_root, @source_name)
    hsk_dir = Path.join(repo_dir, @subpath)

    unless opts[:skip_fetch] do
      ensure_repo_cloned(repo_dir, hsk_dir, opts[:force_fetch] || false)
    end

    if File.dir?(hsk_dir) do
      count = index_directory(hsk_dir, sounds_root)
      Mix.shell().info("Indexed #{count} audio entries from #{@source_name} (#{@subpath}).")
    else
      Mix.shell().error("Audio directory not found at #{hsk_dir}. Run without --skip-fetch.")
    end
  end

  defp ensure_repo_cloned(repo_dir, hsk_dir, force_fetch?) do
    cond do
      force_fetch? ->
        File.rm_rf!(repo_dir)
        clone_repo(repo_dir)

      has_mp3_files?(hsk_dir) ->
        Mix.shell().info("Audio files already present at #{hsk_dir}, skipping clone.")

      File.dir?(Path.join(repo_dir, ".git")) ->
        Mix.shell().info("Completing sparse checkout in #{repo_dir}...")
        checkout_subpath(repo_dir)

      File.exists?(repo_dir) ->
        Mix.shell().info("Cleaning incomplete directory #{repo_dir} before cloning...")
        File.rm_rf!(repo_dir)
        clone_repo(repo_dir)

      true ->
        clone_repo(repo_dir)
    end
  end

  defp has_mp3_files?(dir) do
    File.dir?(dir) and Path.wildcard(Path.join(dir, "cmn-*.mp3")) != []
  end

  defp clone_repo(repo_dir) do
    File.mkdir_p!(Path.dirname(repo_dir))
    Mix.shell().info("Cloning #{@repo_url} (depth=1, sparse #{@subpath})...")

    {_, 0} =
      System.cmd(
        "git",
        [
          "clone",
          "--depth=1",
          "--filter=blob:none",
          "--sparse",
          @repo_url,
          repo_dir
        ],
        into: IO.stream(:stdio, :line)
      )

    checkout_subpath(repo_dir)
  end

  defp checkout_subpath(repo_dir) do
    {_, 0} =
      System.cmd(
        "git",
        ["-C", repo_dir, "sparse-checkout", "set", @subpath],
        into: IO.stream(:stdio, :line)
      )
  end

  defp index_directory(hsk_dir, sounds_root) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    entries =
      hsk_dir
      |> Path.join("cmn-*.mp3")
      |> Path.wildcard()
      |> Enum.flat_map(fn full_path ->
        filename = Path.basename(full_path)

        case Regex.run(~r/^cmn-(.+)\.mp3$/, filename) do
          [_, term] when term != "" ->
            rel_path = Path.relative_to(full_path, sounds_root)

            [
              %{
                term: term,
                source: @source_name,
                rel_path: rel_path,
                speaker: @speaker_name,
                quality: @quality,
                inserted_at: now,
                updated_at: now
              }
            ]

          _ ->
            []
        end
      end)

    entries
    |> Enum.chunk_every(500)
    |> Enum.each(fn batch ->
      Repo.insert_all(
        AudioEntry,
        batch,
        on_conflict: {:replace, [:rel_path, :speaker, :quality, :updated_at]},
        conflict_target: [:term, :source]
      )
    end)

    length(entries)
  end
end
