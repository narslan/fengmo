<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/banner_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/banner_light.png" />
    <img alt="Fèngmò (凤墨) Banner" src="docs/images/banner_light.png" width="100%" />
  </picture>
</div>

# fèngmò (凤墨)

`fèngmò (凤墨 / 鳳墨)` is a zero-latency Mandarin dictionary built with Elixir, Phoenix, and [blendend](https://github.com/narslan/blendend) (Blend2D).

While web-based dictionaries are rich in data, looping stroke-order animations make it difficult to study complex characters at your own pace.

Fèngmò (凤墨) displays each stroke on its own individual card so you can examine how every stroke is formed in isolation and in relation to the whole character, alongside radical decomposition, ancient script forms (Oracle Bone, Bronze, and Seal), native speaker audio pronunciation, and customizable calligraphy color palettes.

Network round-trips add friction to simple lookups too. Fèngmò (凤墨) installs locally, and it is very fast.

## Features

- **Characters Studio (`/character`)**: Tianzige (田字格) vector stroke rendering, step-by-step cumulative stroke cards, radical & component decomposition icons, Oracle Bone / Bronze / Seal script strips, and native audio playback.
- **Dictionary (`/dictionary`)**: Instant SQLite + FTS5 search across Simplified Chinese, Traditional Chinese, Pinyin (numbered, tone-marked, or compact), and English definitions, plus related compounds and native audio playback.
- **Swatches Studio (`/swatches`)**: Curated light (Xuan Paper) and dark (Ink Stone) calligraphy color palettes powered by [BlendendPalette](https://github.com/narslan/blendend_palette), synced globally across all rendered canvases and page themes.

## Preview

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/preview_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/preview_light.png" />
    <img alt="Fèngmò Character Studio Preview" src="docs/images/preview_light.png" width="100%" />
  </picture>
</div>

## Quick Start

### Prerequisites

- Elixir (`~> 1.18`)
- `git` (used by `mix setup` to fetch `audio-cmn` recordings)

### Installation & Setup

1. Clone the repository:

```sh
git clone https://github.com/narslan/fengmo.git
cd fengmo
mix setup
mix phx.server
# Open http://localhost:4000 in your browser
```

## Custom Color Palettes

`fèngmò` uses [`blendend_palette`](https://github.com) to theme the stroke canvas and dictionary/vocabulary cards. You can add your own custom color palettes.

1. Uncomment the `:blendend_palette` configuration in `config/config.exs`:

   ```elixir
   config :blendend_palette,
     palette_paths: ["priv/palettes"],
     include_built_in: true
   ```

2. Create a `priv/palettes/` directory and add one or more `.json` files containing a list of palette definitions (the filename becomes the palette source unless `"source"` is specified):

   ```json
   [
     {
       "name": "custom_imperial_palette",
       "colors": ["#1c2b22", "#2f6f4e", "#b91c1c"],
       "background": "#f4f7f2",
       "ink": "#1c2b22",
       "stroke": "#1c2b22",
       "border": "#c9d4cc",
       "grid": "#dde6df"
     }
   ]
   ```

## Related Projects

- [MandarinPitchPhx](https://github.com/narslan/mandarin_pitch_phx) — A companion Phoenix application for Mandarin learners that extracts vocal pitch contours from microphone input or `.mp3` recordings (via aubio NIFs) and renders real-time tone contour visualizations with `blendend`. While Fèngmò focuses on character structure, MandarinPitchPhx helps practice Mandarin tone pronunciation.
- [BlendendPalette](https://github.com/narslan/blendend_palette) — Curated color palettes for `blendend` 2D canvases.
- [blendend](https://github.com/narslan/blendend) — Elixir NIF bindings for the Blend2D 2D vector graphics engine.

## Data Sources & Licenses

`fèngmò` relies on the following open-source datasets, recordings, and typefaces.
Special thanks to all the creators, speakers, and maintainers who crafted and shared these resources openly.
If you redistribute builds or pre-seeded databases generated from these sources,
please retain their respective attribution and license terms:

- **Dictionary Definitions — CC-CEDICT**
  - **License:** Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)
  - **Attribution:** Chinese–English dictionary entries are sourced from CC-CEDICT (originally based on CEDICT by Paul Andrew Denisowski). Any redistributed or adapted database tables derived from CC-CEDICT must remain under CC BY-SA 4.0 with attribution.
- **Stroke Order & Character Decomposition — Make Me a Hanzi**
  - **License:** Dual-licensed by dataset file:
    - Stroke vector graphics (`graphics.txt` / SVGs), derived from Arphic PL KaitiM GB and Arphic PL UKai, are licensed under the Arphic Public License (APL).
    - Character metadata (`dictionary.txt`), derived from Unihan and CJKlib, is licensed under the GNU Lesser General Public License v3.0 (LGPL-3.0).
  - **Attribution:** Created by Shaunak Kishore using font data released by Arphic Technology Co., Ltd.
- **Native Mandarin Audio Recordings — [Audio-CMN](https://github.com/hugolpz/audio-cmn)**
  - **License:** Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)
  - **Attribution:** Audio-CMN (CC BY-SA 4.0, 2015), Chen Wang, Yue Tan, Nicolas Vion, Hugo Pierre Lopez.
- **Fonts**
  - Chine-Culture fonts, Maple Mono, Alegreya (`Alegreya-Italic.otf`), Alegreya Sans (`AlegreyaSans-Regular.otf`, `AlegreyaSans-Medium.otf`), and LXGW WenKai TC (`LXGWWenKaiTC-Regular.ttf`) under `priv/fonts` are licensed under the SIL Open Font License 1.1.
  - `FandolKai-Regular.otf` is licensed under the GPL with the GPL font exception.
