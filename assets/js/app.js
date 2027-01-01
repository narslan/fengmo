import "phoenix_html";
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import { hooks as colocatedHooks } from "phoenix-colocated/fengmo";
import topbar from "../vendor/topbar";

const PALETTE_STORAGE_KEY = "fengmo_active_palette";

// In assets/js/app.js inside your Hooks object:
const RUNTIME_FOOTER_KEY = "fengmo:show_runtime_footer";

window.isRuntimeFooterEnabled = () => {
  const saved = localStorage.getItem(RUNTIME_FOOTER_KEY);
  return saved === null ? true : saved === "true";
};

RuntimeFooterPref = {
  mounted() {
    this.pushEvent("sync-runtime-footer-pref", {
      enabled: window.isRuntimeFooterEnabled()
    });

    this.handleEvent("set-runtime-footer-pref", ({ enabled }) => {
      localStorage.setItem(RUNTIME_FOOTER_KEY, String(Boolean(enabled)));
      window.dispatchEvent(
        new CustomEvent("fengmo:runtime-footer-changed", { detail: { enabled } })
      );
    });

    this._onStorage = (e) => {
      if (e.key === RUNTIME_FOOTER_KEY) {
        this.pushEvent("sync-runtime-footer-pref", {
          enabled: window.isRuntimeFooterEnabled()
        });
      }
    };
    window.addEventListener("storage", this._onStorage);
  },

  destroyed() {
    window.removeEventListener("storage", this._onStorage);
  }
};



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
    window.removeEventListener(
      "fengmo:palette-changed",
      this._onPaletteChanged,
    );
    window.removeEventListener("fengmo:theme-changed", this._onThemeChanged);
  },
};

// AUDIO PLAYER HOOK START
let currentAudio = null;
let currentAudioBtn = null;

const AudioPlayer = {
  mounted() {
    this.el.addEventListener("click", (e) => {
      e.preventDefault();
      e.stopPropagation();

      const src = this.el.dataset.src;
      if (!src) return;

      if (currentAudio) {
        currentAudio.pause();
        currentAudio.currentTime = 0;
        if (currentAudioBtn) currentAudioBtn.classList.remove("is-playing");
      }

      const audio = new Audio(encodeURI(src));
      currentAudio = audio;
      currentAudioBtn = this.el;
      this.el.classList.add("is-playing");

      const cleanup = () => {
        this.el.classList.remove("is-playing");
        if (currentAudio === audio) {
          currentAudio = null;
          currentAudioBtn = null;
        }
      };

      audio.addEventListener("ended", cleanup);
      audio.addEventListener("error", cleanup);
      audio.play().catch(cleanup);
    });
  },
};
// AUDIO PLAYER HOOK END
const csrfToken = document
  .querySelector("meta[name='csrf-token']")
  .getAttribute("content");
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  hooks: { ...colocatedHooks, SearchHistory, AudioPlayer, RuntimeFooterPref },
});

topbar.config({ barColors: { 0: "#29d" }, shadowColor: "rgba(0, 0, 0, .3)" });
window.addEventListener("phx:page-loading-start", (_info) => topbar.show(300));
window.addEventListener("phx:page-loading-stop", (_info) => topbar.hide());

liveSocket.connect();
window.liveSocket = liveSocket;
