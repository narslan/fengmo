defmodule FengmoWeb.StudioComponents do
  @moduledoc """
  Shared header, tab navigation, theme switcher, search form, and history bar
  components across Characters, Dictionary, and Swatches views.
  """
  use FengmoWeb, :html
  attr :active_tab, :atom, required: true, values: [:character, :dictionary, :swatches, :debug]
  attr :query, :string, default: nil
  attr :history_key, :string, default: nil
  attr :title, :string, default: "fèngmò (凤墨 / 鳳墨)"
  attr :subtitle, :string, default: "fèngmò • Chinese Character Interface"
  attr :description, :string, default: nil
  attr :runtime_modal_open?, :boolean, default: false
  attr :runtime_modal_image, :string, default: nil
  attr :runtime_modal_error, :string, default: nil

  slot :history_bar
  slot :inner_block

  def studio_header(assigns) do
    resolved_history_key =
      assigns.history_key || default_history_key(assigns.active_tab)

    assigns = assign(assigns, :resolved_history_key, resolved_history_key)

    ~H"""
    <header
      id={"studio-header-#{@active_tab}"}
      phx-hook="SearchHistory"
      data-history-key={@resolved_history_key}
      class="studio-header"
    >
      <div class="studio-topbar">
        <div class="topbar-history">
          {render_slot(@history_bar)}
        </div>

        <div class="topbar-actions">
          <nav class="studio-tabs" aria-label="Studio sections">
            <.link
              navigate={tab_path("/character", @query, @active_tab)}
              class="tab-link"
              aria-current={@active_tab == :character && "page"}
            >
              <span>Characters</span>
            </.link>

            <.link
              navigate={tab_path("/dictionary", @query, @active_tab)}
              class="tab-link"
              aria-current={@active_tab == :dictionary && "page"}
            >
              <span>Dictionary</span>
            </.link>

            <.link
              navigate={tab_path("/swatches", @query, @active_tab)}
              class="tab-link"
              aria-current={@active_tab == :swatches && "page"}
            >
              <span>Swatches</span>
            </.link>

            <.link
              navigate={tab_path("/debug/runtime", @query, @active_tab)}
              class="tab-link"
              aria-current={@active_tab == :debug && "page"}
            >
              <span>Runtime</span>
            </.link>
          </nav>

          <button
            :if={@active_tab != :debug}
            type="button"
            phx-click="open-runtime-modal"
            class="tab-link"
            title="Inspect live Blend2D runtime telemetry"
          >
            <span>Stats</span>
          </button>

          <.theme_switcher />
        </div>
      </div>

      {render_slot(@inner_block)}
    </header>

    <.runtime_stats_modal
      show={@runtime_modal_open?}
      image_base64={@runtime_modal_image}
      error={@runtime_modal_error}
    />
    """
  end


  def theme_switcher(assigns) do
    ~H"""
    <div class="theme-switcher" role="group" aria-label="Color theme">
      <button
        type="button"
        phx-click={JS.dispatch("phx:set-theme", detail: %{theme: "light"})}
        class="theme-btn"
        data-theme-option="light"
        title="Xuan Paper (Light)"
        aria-label="Xuan Paper (Light)"
      >
        <svg class="icon-sm" viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">
          <path d="M10 2a.75.75 0 0 1 .75.75v1.5a.75.75 0 0 1-1.5 0v-1.5A.75.75 0 0 1 10 2Zm0 13a.75.75 0 0 1 .75.75v1.5a.75.75 0 0 1-1.5 0v-1.5A.75.75 0 0 1 10 15Zm8-5a.75.75 0 0 1-.75.75h-1.5a.75.75 0 0 1 0-1.5h1.5A.75.75 0 0 1 18 10ZM5 10a.75.75 0 0 1-.75.75h-1.5a.75.75 0 0 1 0-1.5h1.5A.75.75 0 0 1 5 10Zm10.657-5.657a.75.75 0 0 1 0 1.06l-1.06 1.061a.75.75 0 1 1-1.061-1.06l1.06-1.061a.75.75 0 0 1 1.061 0Zm-9.193 9.193a.75.75 0 0 1 0 1.06l-1.06 1.061a.75.75 0 0 1-1.061-1.06l1.06-1.061a.75.75 0 0 1 1.061 0Zm9.193 2.121a.75.75 0 0 1-1.06 0l-1.061-1.06a.75.75 0 0 1 1.06-1.061l1.061 1.06a.75.75 0 0 1 0 1.061ZM6.464 6.464a.75.75 0 0 1-1.06 0l-1.061-1.06a.75.75 0 0 1 1.06-1.061l1.061 1.06a.75.75 0 0 1 0 1.061ZM10 6.5a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7Z" />
        </svg>
      </button>

      <button
        type="button"
        phx-click={JS.dispatch("phx:set-theme", detail: %{theme: "dark"})}
        class="theme-btn"
        data-theme-option="dark"
        title="Ink Stone (Dark)"
        aria-label="Ink Stone (Dark)"
      >
        <svg class="icon-sm" viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">
          <path
            fill-rule="evenodd"
            d="M7.455 2.004a.75.75 0 0 1 .26.77 7 7 0 0 0 9.958 7.967.75.75 0 0 1 1.067.853A8.5 8.5 0 1 1 6.647 1.921a.75.75 0 0 1 .808.083Z"
            clip-rule="evenodd"
          />
        </svg>
      </button>

      <button
        type="button"
        phx-click={JS.dispatch("phx:set-theme", detail: %{theme: "system"})}
        class="theme-btn"
        data-theme-option="system"
        title="Match System Theme"
        aria-label="Match System Theme"
      >
        <svg class="icon-sm" viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">
          <path
            fill-rule="evenodd"
            d="M2 4.25A2.25 2.25 0 0 1 4.25 2h11.5A2.25 2.25 0 0 1 18 4.25v8.5A2.25 2.25 0 0 1 15.75 15h-3.105a3.501 3.501 0 0 0 1.1 1.677A.75.75 0 0 1 13.26 18H6.74a.75.75 0 0 1-.484-1.323A3.501 3.501 0 0 0 7.355 15H4.25A2.25 2.25 0 0 1 2 12.75v-8.5Zm1.5 0a.75.75 0 0 1 .75-.75h11.5a.75.75 0 0 1 .75.75v7.5a.75.75 0 0 1-.75.75H4.25a.75.75 0 0 1-.75-.75v-7.5Z"
            clip-rule="evenodd"
          />
        </svg>
      </button>
    </div>
    """
  end

  attr :entries, :list, required: true
  attr :id_prefix, :string, default: "audio"

  def audio_button(assigns) do
    ~H"""
    <%= for entry <- @entries do %>
      <button
        type="button"
        id={"#{@id_prefix}-#{entry.id}"}
        phx-hook="AudioPlayer"
        data-src={"/sounds/#{entry.rel_path}"}
        class="audio-btn"
        title={"Play #{entry.term} (#{entry.source})"}
        aria-label={"Play pronunciation for #{entry.term}"}
      >
        <svg
          class="audio-icon"
          viewBox="0 0 20 20"
          fill="currentColor"
          aria-hidden="true"
        >
          <path d="M9.383 3.076A1 1 0 0 1 10 4v12a1 1 0 0 1-1.707.707L4.586 13H2a1 1 0 0 1-1-1V8a1 1 0 0 1 1-1h2.586l3.707-3.707a1 1 0 0 1 1.09-.217ZM14.657 2.929a1 1 0 0 1 1.414 0A9.972 9.972 0 0 1 19 10a9.972 9.972 0 0 1-2.929 7.071 1 1 0 0 1-1.414-1.414A7.971 7.971 0 0 0 17 10c0-2.21-.894-4.208-2.343-5.657a1 1 0 0 1 0-1.414Zm-2.829 2.828a1 1 0 0 1 1.415 0A5.983 5.983 0 0 1 15 10a5.984 5.984 0 0 1-1.757 4.243 1 1 0 0 1-1.415-1.415A3.984 3.984 0 0 0 13 10a3.983 3.983 0 0 0-1.172-2.828 1 1 0 0 1 0-1.415Z" />
        </svg>
        <span class="audio-label">Listen</span>
        <%= if length(@entries) > 1 do %>
          <span class="audio-source-tag">({entry.source})</span>
        <% end %>
      </button>
    <% end %>
    """
  end

  attr :history, :list, required: true
  attr :active, :string, required: true
  attr :single_char_only, :boolean, default: false
  attr :limit, :integer, default: 8

  def search_history_bar(assigns) do
    visible_history =
      assigns.history
      |> Enum.reject(&String.contains?(&1, ":"))
      |> then(fn items ->
        if assigns.single_char_only do
          Enum.filter(items, fn item ->
            String.length(item) == 1 and Regex.match?(~r/\p{Han}/u, item)
          end)
        else
          items
        end
      end)
      |> Enum.take(assigns.limit)

    assigns = assign(assigns, :visible_history, visible_history)

    ~H"""
    <%= if @visible_history != [] do %>
      <div class="history-bar">
        <div class="history-items">
          <span class="history-label" title="Recent history">
            <svg class="icon-xs" viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 1 0 0-16 8 8 0 0 0 0 16Zm.75-13a.75.75 0 0 0-1.5 0v5c0 .414.336.75.75.75h4a.75.75 0 0 0 0-1.5h-3.25V5Z"
                clip-rule="evenodd"
              />
            </svg>
          </span>
          <%= for h <- @visible_history do %>
            <button
              type="button"
              phx-click="select-glyph"
              phx-value-glyph={h}
              class={["history-pill", !@single_char_only && "history-text-pill"]}
              aria-pressed={h == @active}
              title={h}
            >
              {h}
            </button>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end

  attr :swatches_history, :list, required: true
  attr :badges, :map, default: %{}
  attr :active, :string, default: nil
  attr :limit, :integer, default: 5

  def swatches_history(assigns) do
    visible_swatches =
      assigns.swatches_history
      |> Enum.filter(&String.contains?(&1, ":"))
      |> Enum.take(assigns.limit)

    assigns = assign(assigns, :visible_swatches, visible_swatches)

    ~H"""
    <%= if @visible_swatches != [] do %>
      <div class="history-bar">
        <div class="history-items">
          <span class="history-label" title="Recent palettes">
            <svg class="icon-xs" viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 1 0 0-16 8 8 0 0 0 0 16Zm.75-13a.75.75 0 0 0-1.5 0v5c0 .414.336.75.75.75h4a.75.75 0 0 0 0-1.5h-3.25V5Z"
                clip-rule="evenodd"
              />
            </svg>
          </span>
          <%= for h <- @visible_swatches do %>
            <% badge_b64 = Map.get(@badges, h) %>
            <button
              type="button"
              phx-click="select-swatch"
              phx-value-swatch={h}
              class={["history-pill", badge_b64 && "swatch-badge-pill"]}
              aria-pressed={h == @active}
              title={h}
            >
              <%= if badge_b64 do %>
                <img
                  src={"data:image/png;base64," <> badge_b64}
                  alt={h}
                  width="64"
                  height="18"
                />
              <% else %>
                {h}
              <% end %>
            </button>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end

  attr :form, :any, required: true
  attr :id, :string, required: true
  attr :input_id, :string, required: true
  attr :placeholder, :string, required: true
  attr :loading, :boolean, default: false

  def search_form(assigns) do
    ~H"""
    <.form for={@form} id={@id} phx-change="code-change" class="search-form">
      <div class="search-field">
        <span class="search-icon" aria-hidden="true">
          <%= if @loading do %>
            <svg
              class="icon-md is-spinning"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              stroke-width="2"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                d="M16.023 9.348h4.992v-.001M2.985 19.644v-4.992m0 0h4.992m-4.993 0 3.181 3.183a8.25 8.25 0 0 0 13.803-3.7M4.031 9.865a8.25 8.25 0 0 1 13.803-3.7l3.181 3.182m0-4.991v4.99"
              />
            </svg>
          <% else %>
            <svg
              class="icon-md"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
              <path
                fill-rule="evenodd"
                d="M9 3.5a5.5 5.5 0 1 0 0 11 5.5 5.5 0 0 0 0-11ZM2 9a7 7 0 1 1 12.452 4.391l3.328 3.329a.75.75 0 1 1-1.06 1.06l-3.329-3.328A7 7 0 0 1 2 9Z"
                clip-rule="evenodd"
              />
            </svg>
          <% end %>
        </span>
        <.input
          field={@form[:code]}
          id={@input_id}
          type="text"
          phx-debounce="300"
          placeholder={@placeholder}
          class="search-input"
        />
      </div>
    </.form>
    """
  end

  attr :show, :boolean, default: false
  attr :image_base64, :string, default: nil
  attr :error, :string, default: nil
  attr :on_close, :string, default: "close-runtime-modal"
  attr :on_refresh, :string, default: "refresh-runtime-modal"

  def runtime_stats_modal(assigns) do
    ~H"""
    <div
      :if={@show}
      class="modal-backdrop"
      phx-window-keydown={@on_close}
      phx-key="escape"
      role="dialog"
      aria-modal="true"
      aria-labelledby="runtime-modal-title"
    >
      <div class="modal-dialog" phx-click-away={@on_close}>
        <div class="modal-header">
          <h3 id="runtime-modal-title">Blend2D Runtime Telemetry</h3>

          <div class="modal-actions">
            <button type="button" phx-click={@on_refresh} class="glyph-chip is-latin">
              Refresh
            </button>
            <button type="button" phx-click={@on_close} class="glyph-chip is-latin">
              Close (Esc)
            </button>
          </div>
        </div>

        <div class="modal-body">
          <div :if={@error} class="alert-error">
            {@error}
          </div>

          <div :if={@image_base64} class="canvas-stage">
            <img
              src={"data:image/png;base64,#{@image_base64}"}
              alt="Blend2D Runtime Telemetry Card"
            />
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Prepends a non-empty term to navigation history, deduplicating and capping at `limit` items.
  """
  @spec push_history([String.t()], String.t(), pos_integer()) :: [String.t()]
  def push_history(history, term, limit \\ 8) when is_binary(term) do
    term = String.trim(term)

    if term == "" do
      history
    else
      [term | List.delete(history, term)]
      |> Enum.take(limit)
    end
  end

  @doc """
  Updates `:history` in socket assigns and syncs it to browser localStorage under `key`.
  """
  def record_history(socket, term, opts \\ []) when is_binary(term) do
    key = Keyword.get(opts, :key, default_history_key(socket.assigns[:active_tab]))
    limit = Keyword.get(opts, :limit, 8)
    history = push_history(socket.assigns.history, term, limit)
    socket = Phoenix.Component.assign(socket, :history, history)

    if socket.assigns[:history_restored?] do
      Phoenix.LiveView.push_event(socket, "sync-history", %{key: key, history: history})
    else
      socket
    end
  end

  def record_swatches_history(socket, qualified_name, opts \\ [])
      when is_binary(qualified_name) do
    limit = Keyword.get(opts, :limit, 5)
    history = push_history(socket.assigns.swatches_history, qualified_name, limit)
    socket = Phoenix.Component.assign(socket, :swatches_history, history)

    if socket.assigns[:history_restored?] do
      Phoenix.LiveView.push_event(socket, "sync-history", %{
        key: "fengmo_swatches_history",
        history: history
      })
    else
      socket
    end
  end

  defp default_history_key(:swatches), do: "fengmo_swatches_history"
  defp default_history_key(:dictionary), do: "fengmo_dictionary_history"
  defp default_history_key(:debug), do: "fengmo_character_history"

  defp default_history_key(_), do: "fengmo_character_history"

  defp tab_path("/character", _query, _active_tab), do: "/character"
  defp tab_path("/dictionary", _query, _active_tab), do: "/dictionary"
  defp tab_path("/swatches", _query, _active_tab), do: "/swatches"
  defp tab_path("/debug/runtime", _query, _active_tab), do: "/debug/runtime"

  defp tab_path(base, _query, _active_tab), do: base
end
