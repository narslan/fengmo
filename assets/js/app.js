import "phoenix_html";
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import { hooks as colocatedHooks } from "phoenix-colocated/fengmo";
import topbar from "../vendor/topbar";

const PALETTE_STORAGE_KEY = "fengmo_active_palette";

const SearchHistory = {
  historyKey() {
    return this.el.dataset.historyKey || "fengmo_character_history";
  },
  mounted() {
    const key = this.historyKey();
    const saved = JSON.parse(localStorage.getItem(key) || "[]");
    this.pushEvent("restore-history", { key, history: saved });

    const effectiveTheme =
      typeof window.getEffectiveTheme === "function"
        ? window.getEffectiveTheme()
        : document.documentElement.dataset.theme || "light";

    this.pushEvent("theme-changed", { theme: effectiveTheme });

    const activePalette = localStorage.getItem(PALETTE_STORAGE_KEY);
    this.pushEvent("palette-changed", { palette: activePalette });

    this.handleEvent("sync-history", ({ key: eventKey, history }) => {
      localStorage.setItem(eventKey || key, JSON.stringify(history));
    });

    this.handleEvent("set-active-palette", ({ palette }) => {
      if (palette) {
        localStorage.setItem(PALETTE_STORAGE_KEY, palette);
      } else {
        localStorage.removeItem(PALETTE_STORAGE_KEY);
      }
      window.dispatchEvent(
        new CustomEvent("fengmo:palette-changed", { detail: { palette } }),
      );
    });

    this._onPaletteChanged = (e) => {
      this.pushEvent("palette-changed", { palette: e.detail.palette });
    };
    window.addEventListener("fengmo:palette-changed", this._onPaletteChanged);

    this._onThemeChanged = (e) => {
      this.pushEvent("theme-changed", { theme: e.detail.theme });
    };
    window.addEventListener("fengmo:theme-changed", this._onThemeChanged);
  },
  destroyed() {
    window.removeEventListener("fengmo:palette-changed", this._onPaletteChanged);
    window.removeEventListener("fengmo:theme-changed", this._onThemeChanged);
  },
};

const csrfToken = document
  .querySelector("meta[name='csrf-token']")
  .getAttribute("content");
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  hooks: { ...colocatedHooks, SearchHistory },
});

topbar.config({ barColors: { 0: "#29d" }, shadowColor: "rgba(0, 0, 0, .3)" });
window.addEventListener("phx:page-loading-start", (_info) => topbar.show(300));
window.addEventListener("phx:page-loading-stop", (_info) => topbar.hide());

liveSocket.connect();
window.liveSocket = liveSocket;
