defmodule FengmoWeb.StudioComponents do
  @moduledoc """
  Shared header, tab navigation, theme switcher, search form, and inline history bar
  components across Characters, Dictionary, and Swatches views.
  """
  use FengmoWeb, :html

  @character_history_key "fengmo_character_history"
  @dictionary_history_key "fengmo_dictionary_history"
  @swatches_history_key "fengmo_swatches_history"

  attr :active_tab, :atom, required: true, values: [:character, :dictionary, :swatches]
  attr :query, :string, default: nil
  attr :history_key, :string, default: nil

  slot :history_bar
  slot :inner_block

  def studio_header(assigns) do
    resolved_history_key =
      assigns.history_key || history_key_for_tab(assigns.active_tab)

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
              <.icon name="hero-pencil-square" class="icon-sm" />
              <span>Characters (字形 • Strokes)</span>
            </.link>

            <.link
              navigate={tab_path("/dictionary", @query, @active_tab)}
              class="tab-link"
              aria-current={@active_tab == :dictionary && "page"}
            >
              <.icon name="hero-book-open" class="icon-sm" />
              <span>Dictionary (词典 • Definitions)</span>
            </.link>

            <.link
              navigate={tab_path("/swatches", @query, @active_tab)}
              class="tab-link"
              aria-current={@active_tab == :swatches && "page"}
            >
              <.icon name="hero-swatch" class="icon-sm" />
              <span>Swatches (色板 • Palettes)</span>
            </.link>
          </nav>

          <.theme_switcher />
        </div>
      </div>

      {render_slot(@inner_block)}
    </header>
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
      >
        <.icon name="hero-sun" class="icon-sm" />
      </button>

      <button
        type="button"
        phx-click={JS.dispatch("phx:set-theme", detail: %{theme: "dark"})}
        class="theme-btn"
        data-theme-option="dark"
        title="Ink Stone (Dark)"
      >
        <.icon name="hero-moon" class="icon-sm" />
      </button>

      <button
        type="button"
        phx-click={JS.dispatch("phx:set-theme", detail: %{theme: "system"})}
        class="theme-btn"
        data-theme-option="system"
        title="Match System Theme"
      >
        <.icon name="hero-computer-desktop" class="icon-sm" />
      </button>
    </div>
    """
  end

  attr :history, :list, required: true
  attr :active, :string, required: true
  attr :single_char_only, :boolean, default: false
  attr :max_items, :integer, default: 6

  def search_history_bar(assigns) do
    base_history =
      assigns.history
      |> Enum.filter(&is_binary/1)
      |> Enum.reject(&String.contains?(&1, ":"))

    visible_history =
      if assigns.single_char_only do
        base_history
        |> Enum.filter(fn item ->
          String.length(item) == 1 and Regex.match?(~r/\p{Han}/u, item)
        end)
        |> Enum.take(assigns.max_items)
      else
        Enum.take(base_history, assigns.max_items)
      end

    assigns = assign(assigns, :visible_history, visible_history)

    ~H"""
    <%= if length(@visible_history) > 1 do %>
      <div class="history-bar">
        <div class="history-items">
          <span class="history-label" title="Recent history">
            <.icon name="hero-clock" class="icon-xs" />
          </span>
          <%= for h <- @visible_history do %>
            <button
              type="button"
              phx-click="select-glyph"
              phx-value-glyph={h}
              class="history-pill history-text-pill"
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
  attr :max_items, :integer, default: 5

  def swatches_history(assigns) do
    visible_swatches =
      assigns.swatches_history
      |> Enum.filter(&(is_binary(&1) and String.contains?(&1, ":")))
      |> Enum.take(assigns.max_items)

    assigns = assign(assigns, :visible_swatches, visible_swatches)

    ~H"""
    <%= if length(@visible_swatches) > 1 do %>
      <div class="history-bar">
        <div class="history-items">
          <span class="history-label" title="Recent palettes">
            <.icon name="hero-clock" class="icon-xs" />
          </span>
          <%= for h <- @visible_swatches do %>
            <button
              type="button"
              phx-click="select-swatch"
              phx-value-swatch={h}
              class="history-pill swatch-badge-pill"
              aria-pressed={h == @active}
              title={h}
            >
              <%= if b64 = Map.get(@badges, h) do %>
                <img
                  src={"data:image/png;base64," <> b64}
                  alt={h}
                  width="64"
                  height="18"
                  style="display:block;border-radius:4px;"
                />
              <% else %>
                <span>{h}</span>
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
        <span class="search-icon">
          <%= if @loading do %>
            <.icon name="hero-arrow-path" class="icon-md is-spinning" />
          <% else %>
            <.icon name="hero-magnifying-glass" class="icon-md" />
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

  def character_history_key, do: @character_history_key
  def dictionary_history_key, do: @dictionary_history_key
  def swatches_history_key, do: @swatches_history_key

  defp history_key_for_tab(:character), do: @character_history_key
  defp history_key_for_tab(:dictionary), do: @dictionary_history_key
  defp history_key_for_tab(:swatches), do: @swatches_history_key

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
  Updates `:history` in socket assigns and syncs it to the tab's dedicated localStorage key.
  """
  def record_history(socket, term, opts \\ []) when is_binary(term) do
    key = Keyword.get(opts, :key, @character_history_key)
    limit = Keyword.get(opts, :limit, 8)
    history = push_history(socket.assigns.history, term, limit)
    socket = Phoenix.Component.assign(socket, :history, history)

    if socket.assigns[:history_restored?] do
      Phoenix.LiveView.push_event(socket, "sync-history", %{
        key: key,
        history: history
      })
    else
      socket
    end
  end

  @doc """
  Updates `:swatches_history` in socket assigns and syncs it to browser localStorage (capped at 5).
  """
  def record_swatches_history(socket, qualified_name) when is_binary(qualified_name) do
    history = push_history(socket.assigns.swatches_history, qualified_name, 5)
    socket = Phoenix.Component.assign(socket, :swatches_history, history)

    if socket.assigns[:history_restored?] do
      Phoenix.LiveView.push_event(socket, "sync-history", %{
        key: @swatches_history_key,
        history: history
      })
    else
      socket
    end
  end

  defp tab_path("/character", _query, _active_tab), do: "/character"
  defp tab_path("/dictionary", _query, _active_tab), do: "/dictionary"

  defp tab_path(base, query, _active_tab) when is_binary(query) do
    trimmed = String.trim(query)
    if trimmed == "", do: base, else: "#{base}?#{URI.encode_query(q: trimmed)}"
  end

  defp tab_path(base, _query, _active_tab), do: base
end
