defmodule Fengmo.Renderer.RuntimeStats do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Blendend.Runtime.BuildInfo
  alias Fengmo.{BlendendText, Renderer}
  alias Fengmo.Renderer.Telemetry

  @impl true
  def render(mode \\ :dynamic, opts \\ [])
  def render(:system, opts), do: render_system(opts)
  def render(_dynamic, opts), do: render_dynamic(opts)

  @doc """
  Compact footer telemetry banner: live VM/ZM memory, cached JIT pipelines,
  and grouped renderer timings (sum & average).
  """
  @spec render_dynamic(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render_dynamic(opts \\ []) do
    width = Keyword.get(opts, :width, 1380)
    body_family = Keyword.get(opts, :body_family, "Alegreya Sans")
    colors = Renderer.resolve_colors(opts)

    resource_info = Keyword.get_lazy(opts, :resource_info, &Blendend.Runtime.resource_info!/0)
    groups = Keyword.get_lazy(opts, :grouped_stats, fn -> Telemetry.grouped_stats(4) end)

    pad_x = 18
    accent_w = 4
    content_x = pad_x + accent_w + 12

    # Compact height: 1 top summary bar + 1 row per renderer group
    header_h = 38
    row_h = 24
    rows_h = if groups == [], do: 24, else: length(groups) * row_h + 6
    height = header_h + rows_h + 10

    Renderer.safe_draw([label: :runtime_stats], fn ->
      title_fonts = BlendendText.font_pair(18, latin_family: body_family, latin_style: "Bold")
      label_fonts = BlendendText.font_pair(17, latin_family: body_family, latin_style: "Regular")
      val_fonts = BlendendText.font_pair(17, latin_family: body_family, latin_style: "Medium")

      draw width, height do
        clear(fill: colors.bg)
        rect(0, 0, accent_w, height, fill: colors.active)

        # Top summary bar: live VM, ZM, and JIT pipelines
        mem_summary =
          "VM: #{format_bytes(resource_info.vm_used)} / #{format_bytes(resource_info.vm_reserved)} (#{resource_info.vm_block_count} blk)   ·   " <>
            "ZM: #{format_bytes(resource_info.zm_used)} / #{format_bytes(resource_info.zm_reserved)}   ·   " <>
            "JIT Pipelines: #{resource_info.dynamic_pipeline_count}"

        BlendendText.draw_text(title_fonts, content_x, 24, "Blend2D Runtime", fill: colors.ink)
        BlendendText.draw_text(val_fonts, content_x + 165, 24, mem_summary, fill: colors.active)

        line(content_x, 34, width - pad_x, 34, stroke: colors.divider, stroke_width: 1)

        if groups == [] do
          BlendendText.draw_text(
            label_fonts,
            content_x,
            56,
            "No render measurements recorded yet.",
            fill: colors.muted
          )
        else
          Enum.each(Enum.with_index(groups), fn {g, idx} ->
            y = 56 + idx * row_h

            row_text =
              "#{g.label} (×#{g.count})   —   " <>
                "sum: #{g.sum.duration_ms} ms (VM #{format_signed_bytes(g.sum.vm_used)}, JIT #{format_signed_int(g.sum.jit)})   ·   " <>
                "avg: #{g.avg.duration_ms} ms (VM #{format_signed_bytes(g.avg.vm_used)}, JIT #{format_signed_int(g.avg.jit)})"

            BlendendText.draw_text(label_fonts, content_x, y, row_text, fill: colors.ink)
          end)
        end
      end
      |> Renderer.handle_draw_result()
    end)
  end

  @doc """
  Static Blend2D build & host CPU environment card for the Swatches / info view.
  """
  @spec render_system(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render_system(opts \\ []) do
    width = Keyword.get(opts, :width, 760)
    height = 164
    body_family = Keyword.get(opts, :body_family, "Alegreya Sans")
    colors = Renderer.resolve_colors(opts)

    build_info = Blendend.Runtime.build_info!()
    system_info = Blendend.Runtime.system_info!()

    pad_x = 22
    accent_w = 5
    content_x = pad_x + accent_w + 14

    Renderer.safe_draw([label: :runtime_stats], fn ->
      title_fonts = BlendendText.font_pair(26, latin_family: body_family, latin_style: "Bold")
      label_fonts = BlendendText.font_pair(19, latin_family: body_family, latin_style: "Regular")
      val_fonts = BlendendText.font_pair(19, latin_family: body_family, latin_style: "Medium")

      draw width, height do
        clear(fill: colors.bg)
        rect(0, 0, accent_w, height, fill: colors.active)

        header =
          "Blend2D #{BuildInfo.version(build_info)} (#{build_info.build_type}) · #{build_info.compiler_info}"

        BlendendText.draw_text(title_fonts, content_x, 38, header, fill: colors.ink)
        line(content_x, 52, width - pad_x, 52, stroke: colors.divider, stroke_width: 1.5)

        cpu_line =
          "Host CPU: #{String.trim(system_info.cpu_brand)} · #{system_info.core_count}C/#{system_info.thread_count}T (#{system_info.cpu_arch})"

        simd_line =
          "Supported SIMD: #{Enum.map_join(build_info.supported_cpu_features, ", ", &to_string/1)}"

        limits_line =
          "Max Image: #{build_info.max_image_size}×#{build_info.max_image_size}px   ·   Max Threads: #{build_info.max_thread_count}   ·   Page Granularity: #{format_bytes(system_info.allocation_granularity)}"

        BlendendText.draw_text(val_fonts, content_x, 82, cpu_line, fill: colors.ink)
        BlendendText.draw_text(label_fonts, content_x, 110, simd_line, fill: colors.muted)
        BlendendText.draw_text(label_fonts, content_x, 138, limits_line, fill: colors.active)
      end
      |> Renderer.handle_draw_result()
    end)
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024.0, 1)} KB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_048_576.0, 2)} MB"

  defp format_signed_bytes(0), do: "0 B"
  defp format_signed_bytes(n) when n > 0, do: "+#{format_bytes(n)}"
  defp format_signed_bytes(n), do: "-#{format_bytes(abs(n))}"

  defp format_signed_int(0), do: "0"
  defp format_signed_int(n) when n > 0, do: "+#{n}"
  defp format_signed_int(n), do: "#{n}"
end
