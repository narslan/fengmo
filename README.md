<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/banner_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/banner_light.png" />
    <img alt="Fèngmò (凤墨) Banner" src="docs/images/banner_light.png" width="100%" />
  </picture>
</div>

# fèngmò (凤墨)

fèngmò (凤墨 / 鳳墨) is a zero-latency Mandarin dictionary
built with Elixir, Phoenix, and [blendend](https://github.com/narslan/blendend) (Blend2D).

While web-based dictionaries are rich in data, looping stroke-order animations make it difficult to study complex characters at your own pace.

Fèngmò (凤墨) displays each stroke on its own individual card so
we can examine how every stroke formed in isolation
and in relation to the whole character.

Network round-trips add friction to simple lookups too.
Fèngmò (凤墨) installs locally, and it is very fast.

## Preview

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/preview_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/preview_light.png" />
    <img alt="Fèngmò Character Studio Preview" src="docs/images/preview_light.png" width="100%" />
  </picture>
</div>
### Quick Start

#### Prerequisites

• Elixir (~> 1.18)

Installation & Setup

1. Clone the repository:

```sh
git clone https://github.com/narslan/fengmo.git
cd fengmo
mix setup
mix phx.server
#Open http://localhost:4000 in your browser
```

Related Projects

• [MandarinPitchPhx](https://github.com/narslan/mandarin_pitch_phx) — A companion Phoenix application for Mandarin learners that  
extracts vocal pitch contours from microphone input or .mp3 recordings (via aubio NIFs) and renders real-time tone contour visualizations with blendend. While Fèngmò focuses on character structure, MandarinPitchPhx helps practice Mandarin tone pronunciation.

Data Sources & Licenses

Fèngmò relies on the following open-source datasets and typefaces.
If you redistribute builds or pre-seeded databases generated from these sources,
please retain their respective attribution and license terms:

• Dictionary Definitions — CC-CEDICT  
• License: Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)  
• Attribution: Chinese–English dictionary entries are sourced from CC-CEDICT (originally based on CEDICT by Paul Andrew Denisowski).  
Any redistributed or adapted database tables derived from CC-CEDICT must remain under CC BY-SA 4.0 with attribution.  
• Stroke Order & Character Decomposition — Make Me a Hanzi  
• License: Dual-licensed by dataset file:  
• Stroke vector graphics (graphics.txt / SVGs),  
derived from Arphic PL KaitiM GB and Arphic PL UKai, are licensed under the Arphic Public License (APL).  
• Character metadata (dictionary.txt), derived from Unihan and CJKlib, is licensed under the GNU Lesser General Public License v3.0 (LGPL-3.0).  
• Attribution: Created by Shaunak Kishore using font data released by Arphic Technology Co., Ltd.  
• Chine-Culture fonts and Maple Mono fonts under priv/fonts is licensed under the SIL Open Font License 1.1  
• FandolKai-Regular.otf is licensed under the GPL with the GPL font exceptions
