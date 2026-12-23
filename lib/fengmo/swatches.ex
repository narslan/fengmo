defmodule Fengmo.Swatches do
  @moduledoc """
  Renders a compact Tianzige (田字格) canvas preview and sample multi-stroke
  character using the selected `BlendendPalette` so users can immediately see
  how a palette looks on calligraphy grids and stroke order steps.
  """
  use Blendend.Draw

  alias Fengmo.Dictionary
  alias Fengmo.Renderer

  @default_sample_glyph "永"
  @fallback_strokes [
    "M 472 790 Q 515 765 552 720 Q 565 705 552 692 Q 535 678 518 702 Q 485 745 458 775 Q 448 788 472 790 Z",
    "M 340 612 Q 415 628 485 648 Q 505 652 518 635 Q 532 618 515 595 Q 498 560 498 310 Q 498 185 482 140 Q 465 95 442 115 Q 412 145 375 182 Q 362 195 378 198 Q 415 192 435 192 Q 452 192 455 225 Q 460 365 458 585 Q 458 605 438 600 Q 395 588 352 578 Q 332 574 328 592 Q 325 608 340 612 Z",
    "M 215 478 Q 285 492 355 512 Q 375 516 385 498 Q 395 480 378 462 Q 335 415 285 352 Q 235 290 175 245 Q 160 235 175 252 Q 230 315 278 380 Q 315 430 328 462 Q 332 472 318 468 Q 272 455 225 445 Q 205 442 202 460 Q 200 474 215 478 Z",
    "M 665 575 Q 625 530 572 488 Q 558 478 572 495 Q 618 552 652 605 Q 668 625 685 608 Q 698 592 665 575 Z",
    "M 518 515 Q 585 425 668 335 Q 725 278 795 245 Q 815 236 792 228 Q 742 215 695 218 Q 668 220 648 248 Q 585 342 505 498 Q 498 512 518 515 Z"
  ]

  @doc """
  Renders a side-by-side preview of the palette applied to:
    1. A Tianzige calligraphy canvas (`永`)
    2. Sample stroke-order steps tinted with the palette's semantic colors
  """
  @spec render(BlendendPalette.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def render(%BlendendPalette{} = palette, opts \\ []) do
    glyph = Keyword.get(opts, :glyph, @default_sample_glyph)
    strokes = load_sample_strokes(glyph)
    step_strokes = Enum.take(strokes, 4)

    with {:ok, main_b64} <-
           Renderer.render_strokes(
             strokes,
             size: 280,
             padding: 14,
             palette: palette
           ),
         {:ok, steps} <-
           Renderer.render_consecutive_strokes(
             step_strokes,
             size: 132,
             padding: 10,
             palette: palette
           ) do
      compose_preview(main_b64, steps, palette)
    end
  end

  defp compose_preview(main_b64, steps, palette) do
    width = 588
    height = 312
    bg = resolve_bg_color(palette)

    try do
      main_img = main_b64 |> Base.decode64!() |> Blendend.Image.from_data!()

      step_imgs =
        Enum.map(steps, fn %{image_base64: b64} ->
          b64 |> Base.decode64!() |> Blendend.Image.from_data!()
        end)

      draw width, height do
        clear(fill: bg)

        draw_png(main_img, 16, 16)

        Enum.each(Enum.with_index(step_imgs), fn {step_img, idx} ->
          col = rem(idx, 2)
          row = div(idx, 2)
          sx = 312 + col * 144
          sy = 16 + row * 144
          draw_png(step_img, sx, sy)
        end)
      end
    catch
      kind, reason ->
        {:error, Exception.format(kind, reason, __STACKTRACE__)}
    end
  end

  defp draw_png(img, x, y) do
    c = Blendend.Draw.get_canvas()
    Blendend.Canvas.blit_image!(c, img, x * 1.0, y * 1.0)
  end

  defp load_sample_strokes(glyph) do
    case Dictionary.get_character(glyph) do
      %{strokes: [_ | _] = strokes} -> strokes
      _ -> @fallback_strokes
    end
  end

  defp resolve_bg_color(%BlendendPalette{background: "#" <> _ = hex}), do: parse_hex_rgb(hex)
  defp resolve_bg_color(%BlendendPalette{theme: :dark}), do: rgb(38, 35, 32)
  defp resolve_bg_color(_), do: rgb(250, 248, 245)

  defp parse_hex_rgb("#" <> <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>>) do
    with {ri, ""} <- Integer.parse(r, 16),
         {gi, ""} <- Integer.parse(g, 16),
         {bi, ""} <- Integer.parse(b, 16) do
      rgb(ri, gi, bi)
    else
      _ -> rgb(250, 248, 245)
    end
  end

  defp parse_hex_rgb(_), do: rgb(250, 248, 245)
end
