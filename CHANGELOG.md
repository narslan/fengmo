# Changelog

## [0.3.2] - 2026-12-23

### Changed

- **Renderer (`Fengmo.Renderer`)**: Simplified character rendering to use `render_strokes/2` directly for the 700×700 Tianzige canvas, removing the unused `render/2` wrapper and typography fallback helpers (`render_text/2`, `text_layout/1`, and `calculate_draw_x/6`).
- **Character Studio (`FengmoWeb.CharacterLive`)**:
    - Updated async render tasks to invoke `Renderer.render_strokes/2` directly and removed the obsolete `@render_mode` assign and badge.
    - Resolved character stroke paths and ancient script glyph candidates synchronously in the LiveView process before spawning `Task.start/1`, keeping background Blend2D rendering completely decoupled from SQLite/Ecto connections.

### Added

- **Tests (`FengmoWeb.CharacterLiveTest`)**: Added end-to-end LiveView rendering tests verifying Tianzige PNG output, cumulative stroke-order cards, ancient script strips, decomposition component icons, and missing-stroke error handling.

## [0.3.1] - 2026-12-23

### Changed

• Telemetry logs: Silenced verbose LiveView telemetry logs.

### Removed

• Two files were removed which are remnant of swatch development.

## [0.3.1] - 2026-12-21

### Added

• Native Speaker Audio Playback (Audio-CMN): Integrated HSK Mandarin audio recordings via mix fengmo.index_audio (shallow sparse clone of hugolpz/audio-cmn into priv/sounds/audio-cmn), indexed in SQLite (audio_entries with multi-source support), and served statically under /sounds.
• Interactive Audio Player Widgets: Added StudioComponents.audio_button/1 and the AudioPlayer LiveView hook across Characters Studio, Dictionary definitions, and Compound vocabulary cards.

### Changed

• Compact Studio Topbar & Inline SVG Icons: Replaced the large header banner with an inline history bar aligned horizontally alongside concise Characters, Dictionary, and Swatches navigation tabs, and replaced all UI icons with self-contained inline <svg> icons.

## [0.2.0] - 2026-12-20

### Added

• Swatches Studio (/swatches): Interactive palette showcase backed by BlendendPalette, featuring a live Tianzige (永) and cumulative stroke-order preview rendered with blendend.
• Curated Semantic Palettes (fengmo.json): 10 curated light and dark calligraphy themes (xuan_paper, cako_scroll, tsu_indigo, ju_vermilion, qing_celadon, ink_stone, night_lacquer, midnight_indigo, bronze_patina, and obsidian_gold) with explicit background, stroke, ink, border, and grid roles.
• Global Canvas Palette Sync: Ability to apply any Swatches palette across all LiveView canvases via localStorage (fengmo_active_palette), with automatic light/dark theme harmonization when switching page themes.
• Visual Swatch History Badges: Rendered fixed-size (64×18) Blendend color strip badges in the Swatches history bar.

### Changed

• Compact Studio Topbar: Replaced the large header banner with an inline history bar aligned horizontally alongside concise Characters, Dictionary, and Swatches navigation tabs.
• Isolated Tab Histories: Separated localStorage history keys for Characters (up to 8 entries), Dictionary (up to 5 entries), and Swatches (up to 5 badges), automatically resuming your last visited character, search term, or palette when returning to a tab.
• Dictionary & Renderer Cleanup: Removed redundant blanket rescue clauses in Fengmo.Dictionary and consolidated safe drawing and theme color resolution in Fengmo.Renderer.

### Fixed

• Unified CJK calligraphy font rendering (--font-cjk) across both Character and Dictionary history pills.
• Prevented dark-mode palettes from resetting to the light default when opening /character or /swatches directly in dark mode.
