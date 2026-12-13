defmodule Mix.Tasks.Fengmo.FetchAssets do
  @shortdoc "Downloads and verifies external fonts and dictionary datasets into priv/"
  @moduledoc """
  Fetches pinned fonts and dictionary snapshots defined in `priv/assets_manifest.json`
  and verifies their SHA-256 checksums.

  ## Usage

      mix fengmo.fetch_assets
      mix fengmo.fetch_assets --only font
      mix fengmo.fetch_assets --only data
      mix fengmo.fetch_assets --force
  """

  use Mix.Task

  @manifest_path "priv/assets_manifest.json"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [only: :string, force: :boolean]
      )

    {:ok, _} = Application.ensure_all_started(:inets)
    {:ok, _} = Application.ensure_all_started(:ssl)

    assets =
      @manifest_path
      |> File.read!()
      |> JSON.decode!()
      |> Map.fetch!("assets")
      |> filter_assets(opts[:only])

    Enum.each(assets, fn asset ->
      process_asset(asset, Keyword.get(opts, :force, false))
    end)

    Mix.shell().info([:green, "All requested assets verified."])
  end

  defp filter_assets(assets, nil), do: assets
  defp filter_assets(assets, category), do: Enum.filter(assets, &(&1["category"] == category))

  defp download_file!(url, dest_path) do
    http_opts = [
      ssl: [
        verify: :verify_peer,
        cacerts: :public_key.cacerts_get(),
        customize_hostname_check: [
          match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
        ]
      ],
      autoredirect: true
    ]

    opts = [stream: String.to_charlist(dest_path), sync: true]

    case :httpc.request(:get, {String.to_charlist(url), []}, http_opts, opts) do
      {:ok, :saved_to_file} ->
        :ok

      {:ok, {{_, status, _}, _, _}} ->
        Mix.raise("HTTP error #{status} while downloading #{url}")

      {:error, reason} ->
        Mix.raise("Failed to download #{url}: #{inspect(reason)}")
    end
  end

  defp sha256_file(path) do
    path
    |> File.stream!(65_536)
    |> Enum.reduce(:crypto.hash_init(:sha256), fn chunk, acc ->
      :crypto.hash_update(acc, chunk)
    end)
    |> :crypto.hash_final()
    |> Base.encode16(case: :lower)
  end

  defp process_asset(
         %{"id" => id, "destination" => dest, "url" => url, "sha256" => expected},
         force?
       ) do
    expected = String.downcase(expected)

    if not force? and File.exists?(dest) and sha256_file(dest) == expected do
      Mix.shell().info([:cyan, "✓ [skip] ", :reset, "#{id} already verified at #{dest}"])
      maybe_decompress!(dest, force?)
    else
      Mix.shell().info([:yellow, "↓ [fetch] ", :reset, "#{id} -> #{dest}"])
      File.mkdir_p!(Path.dirname(dest))
      tmp_path = dest <> ".tmp"

      try do
        download_file!(url, tmp_path)
        actual = sha256_file(tmp_path)

        if actual != expected do
          Mix.raise("""
          SHA-256 mismatch for #{id}!
            Expected: #{expected}
            Actual:   #{actual}
          """)
        end

        File.rename!(tmp_path, dest)
        Mix.shell().info([:green, "✓ [ok] ", :reset, "#{id} verified"])
        maybe_decompress!(dest, true)
      after
        File.rm(tmp_path)
      end
    end
  end

  defp maybe_decompress!(gz_path, force?) do
    if String.ends_with?(gz_path, ".gz") do
      out_path = String.replace_suffix(gz_path, ".gz", "")

      if force? or not File.exists?(out_path) do
        Mix.shell().info([:yellow, "📦 [extract] ", :reset, "#{gz_path} -> #{out_path}"])
        tmp_out = out_path <> ".tmp"

        try do
          gunzip_stream!(gz_path, tmp_out)
          File.rename!(tmp_out, out_path)
          Mix.shell().info([:green, "✓ [ok] ", :reset, "extracted #{out_path}"])
        after
          File.rm(tmp_out)
        end
      end
    end
  end

  defp gunzip_stream!(gz_path, out_path) do
    z = :zlib.open()
    # 16 + MAX_WBITS (15) = 31 tells zlib to decode standard gzip headers
    :ok = :zlib.inflateInit(z, 31)

    try do
      File.open!(out_path, [:write, :binary], fn out_io ->
        gz_path
        |> File.stream!(65_536)
        |> Enum.each(fn chunk ->
          decompressed = :zlib.inflate(z, chunk)
          IO.binwrite(out_io, decompressed)
        end)

        :ok = :zlib.inflateEnd(z)
      end)
    after
      :zlib.close(z)
    end
  end
end
