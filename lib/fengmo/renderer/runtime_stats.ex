defmodule Fengmo.Renderer.RuntimeStats do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Blendend.Runtime.{BuildInfo, Measurement}
  alias Fengmo.{BlendendText, Renderer}
  alias Fengmo.Renderer.Telemetry

  @impl true
  @spec render(:live | map(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render(data \\ :live, opts \\ [])

  def render(:live, opts) do
    data = %{
      build_info: Blendend.Runtime.build_info!(),
      system_info: Blendend.Runtime.system_info!(),
      resource_info: Blendend.Runtime.resource_info!(),
      measurements: Keyword.get_lazy(opts, :measurements, fn -> Telemetry.recent(6) end)
    }

    render(data, opts)
  end

   def render(:live, opts) do
    data = %{
      build_info: Blendend.Runtime.build_info!(),
      system_info: Blendend.Runtime.system_info!(),
      resource_info: Blendend.Runtime.resource_info!(),
      grouped_stats: Keyword.get_lazy(opts, :grouped_stats, fn -> Telemetry.grouped_stats(5) end)
    }

    render(data, opts)
  end

  def render(%{} = data, opts) do
    width = Keyword.get(opts, :width, 820)
    body_family = Keyword.get(opts, :body_family, "Alegreya Sans")
    colors = Renderer.resolve_colors(opts)

    build_info = Map.get(data, :build_info) || Blendend.Runtime.build_info!()
    system_info = Map.get(data, :system_info) || Blendend.Runtime.system_info!()
    resource_info = Map.get(data, :resource_info) || Blendend.Runtime.resource_info!()
    groups = data |> Map.get(:grouped_stats, []) |> Enum.take(5)

    pad_x = 24
    accent_w = 5
    content_x = pad_x + accent_w + 14
    content_w = width - content_x - pad_x

    # Each group renders 2 rows (sum + avg) + 8px gap between groups
    group_block_h = 26 * 2 + 8
    stats_header_h = if groups != [], do: 44, else: 0
    stats_rows_h = length(groups) * group_block_h
    height = 310 + stats_header_h + stats_rows_h

    Renderer.safe_draw([label: :runtime_stats], fn ->
      title_fonts = BlendendText.font_pair(28, latin_family: body_family, latin_style: "Bold")
      sub_fonts = BlendendText.font_pair(20, latin_family: body_family, latin_style: "Regular")
      section_fonts = BlendendText.font_pair(21, latin_family: body_family, latin_style: "Bold")
      label_fonts = BlendendText.font_pair(19, latin_family: body_family, latin_style: "Regular")
      val_fonts = BlendendText.font_pair(19, latin_family: body_family, latin_style: "Medium")

      draw width, height do
        clear(fill: colors.bg)
        rect(0, 0, accent_w, height, fill: colors.active)

        # --- Header & Memory Gauges (unchanged) ---
        version_str = "Blend2D #{BuildInfo.version(build_info)} (#{build_info.build_type})"
        BlendendText.draw_text(title_fonts, content_x, 40, version_str, fill: colors.ink)

        cpu_summary =
          "#{String.trim(system_info.cpu_brand)} · #{system_info.core_count}C/#{system_info.thread_count}T (#{system_info.cpu_arch})"

        BlendendText.draw_text(sub_fonts, content_x, 66, cpu_summary, fill: colors.muted)

        simd_str =
          "SIMD: #{Enum.map_join(build_info.supported_cpu_features, ", ", &to_string/1)} · Compiler: #{build_info.compiler_info}"

        BlendendText.draw_text(sub_fonts, content_x, 90, simd_str, fill: colors.muted)

        line(content_x, 108, width - pad_x, 108, stroke: colors.divider, stroke_width: 1.5)

        BlendendText.draw_text(section_fonts, content_x, 138, "Runtime Memory & JIT Pipelines",
          fill: colors.ink
        )

        draw_memory_row(
          label_fonts,
          val_fonts,
          colors,
          content_x,
          content_w,
          168,
          "Virtual Memory (VM)",
          resource_info.vm_used,
          resource_info.vm_reserved,
          "#{resource_info.vm_block_count} blocks · overhead #{format_bytes(resource_info.vm_overhead)}"
        )

        draw_memory_row(
          label_fonts,
          val_fonts,
          colors,
          content_x,
          content_w,
          224,
          "Zeroed Memory (ZM)",
          resource_info.zm_used,
          resource_info.zm_reserved,
          "#{resource_info.zm_block_count} blocks · overhead #{format_bytes(resource_info.zm_overhead)}"
        )

        pipeline_line =
          "Cached JIT Pipelines: #{resource_info.dynamic_pipeline_count}   ·   Max Image: #{build_info.max_image_size}px   ·   Max Threads: #{build_info.max_thread_count}"

        BlendendText.draw_text(val_fonts, content_x, 282, pipeline_line, fill: colors.active)

        # --- Aggregated Renderer Timings (Sum & Avg per Renderer) ---
        if groups != [] do
          line(content_x, 304, width - pad_x, 304, stroke: colors.divider, stroke_width: 1.5)

          BlendendText.draw_text(
            section_fonts,
            content_x,
            332,
            "Renderer Timings (Sum & Average)",
            fill: colors.ink
          )

          Enum.each(Enum.with_index(groups), fn {g, idx} ->
            base_y = 362 + idx * group_block_h

            draw_stat_line(
              label_fonts,
              val_fonts,
              colors,
              content_x,
              base_y,
              "#{g.label}_sum (×#{g.count})",
              g.sum
            )

            draw_stat_line(
              label_fonts,
              val_fonts,
              colors,
              content_x,
              base_y + 26,
              "#{g.label}_avg",
              g.avg
            )
          end)
        end
      end
      |> Renderer.handle_draw_result()
    end)
  end

  defp draw_stat_line(label_fonts, val_fonts, colors, x, y, name, stats) do
    BlendendText.draw_text(label_fonts, x, y, name, fill: colors.ink)
    BlendendText.draw_text(val_fonts, x + 330, y, "#{stats.duration_ms} ms", fill: colors.active)

    mem_str = "VM #{format_signed_bytes(stats.vm_used)}   JIT #{format_signed_int(stats.jit)}"
    BlendendText.draw_text(label_fonts, x + 455, y, mem_str, fill: colors.muted)
  end


  defp draw_memory_row(label_fonts, val_fonts, colors, x, width, y, title, used, reserved, meta) do
    ratio = if reserved > 0, do: min(used / reserved, 1.0), else: 0.0
    stat_str = "#{format_bytes(used)} / #{format_bytes(reserved)} (#{meta})"

    BlendendText.draw_text(label_fonts, x, y, title, fill: colors.ink)

    stat_w = BlendendText.measure_width(val_fonts, stat_str)
    BlendendText.draw_text(val_fonts, x + width - stat_w, y, stat_str, fill: colors.muted)

    bar_y = y + 10
    bar_h = 8
    round_rect(x, bar_y, width, bar_h, 4, 4, fill: colors.divider)

    if ratio > 0.0 do
      fill_w = max(width * ratio, 8.0)
      round_rect(x, bar_y, fill_w, bar_h, 4, 4, fill: colors.active)
    end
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
