# Changelog

## [Unreleased]

### Added
- **Live Blend2D Runtime Telemetry Footer (`Fengmo.Renderer.RuntimeStats` & `RuntimeFooterHook`)**: Instrumented `Fengmo.Renderer.safe_draw/2` with `Blendend.Runtime.measure/2` and `:telemetry` events (`[:fengmo, :renderer, :draw]`), aggregated per-renderer `sum` and `avg` durations/memory deltas in an ETS ring buffer (`Fengmo.Renderer.Telemetry`), and rendered a live telemetry footer across studio LiveViews.
- **Static Blend2D Build & Host System Info Card**: Added `Fengmo.Renderer.render_runtime_system_info/1` to display Blend2D version, build mode, compiler, supported SIMD features, and host CPU details on the Settings page.
- **Persistent Footer Telemetry Toggle**: Added a `localStorage`-synced toggle (`RuntimeFooterPref` hook) inside the System Info card header to show or collapse the live footer telemetry canvas across sessions.

### Changed
- **Renamed Swatches Tab to Settings**: Updated the navigation label from `Swatches` to `Settings` to reflect its expanded role managing both color palettes and runtime telemetry preferences.

## [0.4.2]- 2026-01-27

### Changed
- **Modularized Blend2D Renderer (`Fengmo.Renderer`)**: Extracted monolithic rendering routines into dedicated submodules under `Fengmo.Renderer.*` (`AncientScript`, `CharacterTianZiGe`, `ConsecutiveStrokes`, `ComponentIcon`, `DictionaryEntry`, `DictionaryCompoundCard`, `SwatchBadge`, and `Swatches`) implementing the `Fengmo.Renderer` `@behaviour`.
- **Centralized Canvas Primitives & Palette Resolution**: Consolidated SVG stroke path parsing (`build_stroke_path/3`), Tianzige grid drawing (`draw_tianzige_grid/3`), safe Blend2D execution (`safe_draw/1`), and `BlendendPalette` theme/color resolution (`resolve_colors/1`, `resolve_color/1`) inside `Fengmo.Renderer` with `defdelegate` public entrypoints.
- **Unified Swatch Rendering**: Moved `SwatchBadge` and `Swatches` under the `Fengmo.Renderer` namespace and updated `FengmoWeb.SwatchesLive` to render badges and palette previews through `Fengmo.Renderer`.

## [0.4.1]- 2026-12-26

Added

- Custom Palette Support (config/config.exs, README.md):
- Updated :blendend_palette dependency to support loading custom JSON color palettes from user-configured directories (priv/palettes).
- Added a commented :blendend_palette configuration block in config/config.exs and documented custom palette setup in README.md.

Fixed

- Immediate Theme Synchronization Across `blendend` Canvases (FengmoWeb.DictionaryLive, FengmoWeb.CharacterLive):
- Fixed a theme comparison bug in handle_event("theme-changed", ...) where :theme was assigned to the socket before comparing against the previous theme, causing `blendend` canvases to skip re-rendering when toggling between light and dark modes with the default palette.
- Added unique DOM id attributes (dict-entry-#{entry.id} and compound-card-#{compound.id}) in dictionary_live.html.heex so LiveView updates rendered PNG src attributes immediately in place.
- Added LiveView integration regression tests in DictionaryLiveTest and CharacterLiveTest verifying immediate `blendend` canvas re-rendering on theme toggles.
- Change License of Fandol Kai to GPL in assets_manifest.json

## [0.4.0]- 2026-12-25

### Added

- Blend2D Dictionary & Compound Cards (Fengmo.Renderer):
- Added render_dictionary_entry_card/2 and render_compound_card/2 to typeset CC-CEDICT dictionary entries and related vocabulary cards onto `blendend` canvases using Fandol Kai for headwords, Alegreya (Italic) for tone-marked Pinyin, Maple Mono for bracketed numbered Pinyin, and Alegreya Sans for wrapped English definitions.
- Traditional Chinese Font Fallback & Line Wrapping (Fengmo.BlendendText):
- Added automatic glyph-level fallback from Fandol Kai to LXGW WenKai TC (Regular) when rendering Traditional Chinese characters missing from Fandol Kai.
- Extended font_pair/2 to accept custom Latin font families (Alegreya, Alegreya Sans, Maple Mono) and added greedy multiline wrap_text/4 with "…" truncation.
- Integration Tests (FengmoWeb.DictionaryLiveTest):
- Added LiveView integration tests covering Han vs. English query behavior, Blend2D entry and compound card rendering, Traditional glyph fallback, palette/theme synchronization, and stale render cancellation.

### Changed

- Dictionary View (FengmoWeb.DictionaryLive):
  Replaced static HTML entry/compound bodies with asynchronous, cancellable Blend2D canvas cards (schedule_cards_render/1) that discard superseded renders on rapid typing while keeping interactive audio playback and per-character stroke links accessible.
- Restricted compound card queries and rendering to inputs containing Han characters.
- Removed duplicate headword buttons from entry headers to give multi-character stroke inspection badges more room, stacked
  tone-marked Pinyin directly beneath simplified headwords inside rendered cards, and omitted bracketed numbered Pinyin from card headers.

## [0.3.2] - 2026-12-23

### Changed

- **Renderer (`Fengmo.Renderer`)**: Simplified character rendering to use `render_strokes/2` directly for the 700×700 Tianzige canvas, removing the unused `render/2` wrapper and typography fallback helpers (`render_text/2`, `text_layout/1`, and `calculate_draw_x/6`).
- **Character Studio (`FengmoWeb.CharacterLive`)**:
  - Updated async render tasks to invoke `Renderer.render_strokes/2` directly and removed the obsolete `@render_mode` assign and badge.
  - Resolved character stroke paths and ancient script glyph candidates synchronously in the LiveView process before spawning `Task.start/1`, keeping background Blend2D rendering completely decoupled from SQLite/Ecto connections.

### Added

- **Tests (`FengmoWeb.CharacterLiveTest`)**: Added LiveView integration tests verifying Tianzige PNG output, cumulative stroke-order cards, ancient script strips, decomposition component icons, and missing-stroke error handling.

## [0.3.1] - 2026-12-23

### Changed

- Telemetry logs: Silenced verbose LiveView telemetry logs.

### Removed

- Two files were removed which are remnant of swatch development.

## [0.3.1] - 2026-12-21

### Added

- Native Speaker Audio Playback (Audio-CMN): Integrated HSK Mandarin audio recordings via mix fengmo.index_audio (shallow sparse clone of hugolpz/audio-cmn into priv/sounds/audio-cmn), indexed in SQLite (audio_entries with multi-source support), and served statically under /sounds.
- Interactive Audio Player Widgets: Added StudioComponents.audio_button/1 and the AudioPlayer LiveView hook across Characters Studio, Dictionary definitions, and Compound vocabulary cards.

### Changed

- Compact Studio Topbar & Inline SVG Icons: Replaced the large header banner with an inline history bar aligned horizontally alongside concise Characters, Dictionary, and Swatches navigation tabs, and replaced all UI icons with self-contained inline <svg> icons.

## [0.2.0] - 2026-12-20

### Added

- Swatches Studio (/swatches): Interactive palette showcase backed by BlendendPalette, featuring a live Tianzige (永) and cumulative stroke-order preview rendered with `blendend`.
- Curated Semantic Palettes (fengmo.json): 10 curated light and dark calligraphy themes (xuan_paper, cako_scroll, tsu_indigo, ju_vermilion, qing_celadon, ink_stone, night_lacquer, midnight_indigo, bronze_patina, and obsidian_gold) with explicit background, stroke, ink, border, and grid roles.
- Global Canvas Palette Sync: Ability to apply any Swatches palette across all LiveView canvases via localStorage (fengmo_active_palette), with automatic light/dark theme harmonization when switching page themes.
- Visual Swatch History Badges: Rendered fixed-size (64×18) Blendend color strip badges in the Swatches history bar.

### Changed

- Compact Studio Topbar: Replaced the large header banner with an inline history bar aligned horizontally alongside concise Characters, Dictionary, and Swatches navigation tabs.
- Isolated Tab Histories: Separated localStorage history keys for Characters (up to 8 entries), Dictionary (up to 5 entries), and Swatches (up to 5 badges), automatically resuming your last visited character, search term, or palette when returning to a tab.
- Dictionary & Renderer Cleanup: Removed redundant blanket rescue clauses in Fengmo.Dictionary and consolidated safe drawing and theme color resolution in Fengmo.Renderer.

### Fixed

- Unified CJK calligraphy font rendering (--font-cjk) across both Character and Dictionary history pills.
- Prevented dark-mode palettes from resetting to the light default when opening /character or /swatches directly in dark mode.
