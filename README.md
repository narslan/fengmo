# fèngmò (凤墨)

fèngmò (凤墨 / 鳳墨) is an offline, zero-latency desktop Mandarin dictionary built with Elixir, Phoenix, and blendend (Blend2D).
Web-based dictionaries are rich in data.
But network round-trips add friction to simple lookups
and looping stroke-order animations make it difficult to study complex characters at your own pace.
Fèngmò solves both problems by pairing a local SQLite database with native 2D vector rendering:
Each stroke is displayed on its own individual card so you can examine how every stroke is formed in isolation and in relation to the whole character. alongside its historical evolution across oracle bone, bronze, seal, and clerical scripts.

### Setup

```sh

```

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
• Oracle Bone Script Typography — Oracular (镜原甲骨文)
• License: SIL Open Font License 1.1 (OFL-1.1)
• Attribution: Oracular-Regular and Oracular-Inverted are bundled/used under the SIL Open Font License 1.1. Under OFL-1.1, the font files may be freely used, embedded, and bundled with software provided they are not sold standalone and retain their copyright notice and license text.
