defmodule Fengmo.Renderer.RuntimeStats do
  @behaviour Fengmo.Renderer
  use Blendend.Draw
  alias Blendend.Runtime.{BuildInfo, Measurement, ResourceInfo, SystemInfo}
  alias Fengmo.{BlendendText, Renderer}

  @impl true
  @doc """
  Renders Blend2D runtime build, system, memory resource, and render measurement
  telemetry onto a Blend2D debug card.

  `data` may be:
    * `:live` — queries `Blendend.Runtime.build_info!/0`, `system_info!/0`, and `resource_info!/0` directly
    * a map with optional `:build_info`, `:system_info`, `:resource_info`, and `:measurements` (`[Measurement.t()]`)
  """
  @spec render(:live | map(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def render(data \\ :live, opts \\ [])

  def render(:live, opts) do
    data = %{
      build_info: Blendend.Runtime.build_info!(),
      system_info: Blendend.Runtime.system_info!(),
      resource_info: Blendend.Runtime.resource_info!(),
      measurements: Keyword.get(opts, :measurements, [])
    }

    render(data, opts)
  end

  def render(%{} = data, opts) do
    width = Keyword.get(opts, :width, 780)
    body_family = Keyword.get(opts, :body_family, "Alegreya Sans")
    colors = Renderer.resolve_colors(opts)

    build_info = Map.get(data, :build_info) || Blendend.Runtime.build_info!()
    system_info = Map.get(data, :system_info) || Blendend.Runtime.system_info!()
    resource_info = Map.get(data, :resource_info) || Blendend.Runtime.resource_info!()
    measurements = data |> Map.get(:measurements, []) |> Enum.take(6)

    pad_x = 24
    accent_w = 5
    content_x = pad_x + accent_w + 14
    content_w = width - content_x - pad_x

    # Dynamic height based on whether recent measurements are included
    meas_header_h = if measurements != [], do: 44, else: 0
    meas_rows_h = length(measurements) * 28
    height = 310 + meas_header_h + meas_rows_h

    Renderer.safe_draw([label: :runtime_stats], fn ->
      title_fonts = BlendendText.font_pair(28, latin_family: body_family, latin_style: "Bold")
      sub_fonts = BlendendText.font_pair(20, latin_family: body_family, latin_style: "Regular")
      section_fonts = BlendendText.font_pair(21, latin_family: body_family, latin_style: "Bold")
      label_fonts = BlendendText.font_pair(20, latin_family: body_family, latin_style: "Regular")
      val_fonts = BlendendText.font_pair(20, latin_family: body_family, latin_style: "Medium")

      draw width, height do
        clear(fill: colors.bg)

        # Left calligraphy accent bar
        rect(0, 0, accent_w, height, fill: colors.active)

        # --- Header: Blend2D Version & Host CPU ---
        version_str = "Blend2D #{BuildInfo.version(build_info)} (#{build_info.build_type})"
        BlendendText.draw_text(title_fonts, content_x, 40, version_str, fill: colors.ink)

        cpu_summary =
          "#{String.trim(system_info.cpu_brand)} · #{system_info.core_count}C/#{system_info.thread_count}T (#{system_info.cpu_arch})"

        BlendendText.draw_text(sub_fonts, content_x, 66, cpu_summary, fill: colors.muted)

        simd_str =
          "SIMD: #{Enum.map_join(build_info.supported_cpu_features, ", ", &to_string/1)} · Compiler: #{build_info.compiler_info}"

        BlendendText.draw_text(sub_fonts, content_x, 90, simd_str, fill: colors.muted)

        line(content_x, 108, width - pad_x, 108, stroke: colors.divider, stroke_width: 1.5)

        # --- Memory & Pipeline Section ---
        BlendendText.draw_text(section_fonts, content_x, 138, "Runtime Memory & JIT Pipelines",
          fill: colors.ink
        )

        # Virtual Memory Gauge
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

        # Zeroed Memory Gauge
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

        # JIT Pipelines & Max Image Limits
        pipeline_line =
          "Cached JIT Pipelines: #{resource_info.dynamic_pipeline_count}   ·   Max Image: #{build_info.max_image_size}px   ·   Max Threads: #{build_info.max_thread_count}"

        BlendendText.draw_text(val_fonts, content_x, 282, pipeline_line, fill: colors.active)

        # --- Recent Render Measurements Table (Optional) ---
        if measurements != [] do
          line(content_x, 304, width - pad_x, 304, stroke: colors.divider, stroke_width: 1.5)

          BlendendText.draw_text(section_fonts, content_x, 332, "Recent Render Measurements",
            fill: colors.ink
          )

          Enum.each(Enum.with_index(measurements), fn {%Measurement{} = m, idx} ->
            y = 360 + idx * 28
            label_str = to_string(m.label || :unnamed)
            ms_str = "#{Measurement.duration_ms(m)} ms"
            vm_delta = format_signed_bytes(m.deltas.vm_used)
            jit_delta = format_signed_int(m.deltas.dynamic_pipeline_count)

            BlendendText.draw_text(label_fonts, content_x, y, label_str, fill: colors.ink)
            BlendendText.draw_text(val_fonts, content_x + 250, y, ms_str, fill: colors.active)

            BlendendText.draw_text(
              label_fonts,
              content_x + 370,
              y,
              "VM #{vm_delta}   JIT #{jit_delta}",
              fill: colors.muted
            )
          end)
        end
      end
      |> Renderer.handle_draw_result()
    end)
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
