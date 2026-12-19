defmodule FengmoWeb.StudioComponents do
  @moduledoc """
  Shared header, tab navigation, theme switcher, search form, and history bar
  components across Characters, Dictionary, and Swatches views.
  """
  use FengmoWeb, :html

  attr :active_tab, :atom, required: true, values: [:character, :dictionary, :swatches]
  attr :query, :string, default: nil
  attr :history_key, :string, default: nil
  attr :title, :string, default: "fèngmò (凤墨 / 鳳墨)"
  attr :subtitle, :string, default: "fèngmò • Chinese Character Interface"
  attr :description, :string, default: nil

  slot :inner_block

  def studio_header(assigns) do
    assigns =
      assign_new(assigns, :resolved_history_key, fn ->
        assigns.history_key || default_history_key(assigns.active_tab)
      end)

    ~H"""
    <header
      id={"studio-header-#{@active_tab}"}
      phx-hook="SearchHistory"
      data-history-key={@resolved_history_key}
      class="studio-header"
    >
      <div class="studio-topbar">
        <h1 class="brand">{@title}</h1>

        <div class="topbar-actions">
          <nav class="studio-tabs" aria-label="Studio sections">
            <.link
              navigate={tab_path("/character", @query)}
              class="tab-link"
              aria-current={@active_tab == :character && "page"}
            >
              <.icon name="hero-pencil-square" class="icon-sm" />
              <span>Characters (字形 • Strokes)</span>
            </.link>

            <.link
              navigate={tab_path("/dictionary", @query)}
              class="tab-link"
              aria-current={@active_tab == :dictionary && "page"}
            >
              <.icon name="hero-book-open" class="icon-sm" />
              <span>Dictionary (词典 • Definitions)</span>
            </.link>

            <.link
              navigate={tab_path("/swatches", @query)}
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

  defp default_history_key(:swatches), do: "fengmo_swatches_history"
  defp default_history_key(_), do: "fengmo_search_history"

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

  def search_history_bar(assigns) do
    visible_history =
      assigns.history
      |> Enum.reject(&swatch_entry?/1)
      |> then(fn items ->
        if assigns.single_char_only do
          Enum.filter(items, fn item ->
            String.length(item) == 1 and Regex.match?(~r/\p{Han}/u, item)
          end)
        else
          items
        end
      end)

    assigns = assign(assigns, :visible_history, visible_history)

    ~H"""
    <%= if length(@visible_history) > 1 do %>
      <div class="history-bar">
        <div class="history-items">
          <span class="history-label">
            <.icon name="hero-clock" class="icon-xs" /> History:
          </span>
          <%= for h <- @visible_history do %>
            <button
              type="button"
              phx-click="select-glyph"
              phx-value-glyph={h}
              class="history-pill"
              aria-pressed={h == @active}
            >
              {h}
            </button>
          <% end %>
        </div>

        <button
          type="button"
          phx-click="clear-history"
          class="btn-ghost"
          title="Clear navigation history"
        >
          <.icon name="hero-trash" class="icon-xs" />
          <span>Clear</span>
        </button>
      </div>
    <% end %>
    """
  end

  attr :swatches_history, :list, required: true
  attr :active, :string, default: nil

  def swatches_history(assigns) do
    visible_swatches = Enum.filter(assigns.swatches_history, &swatch_entry?/1)
    assigns = assign(assigns, :visible_swatches, visible_swatches)

    ~H"""
    <%= if length(@visible_swatches) > 1 do %>
      <div class="history-bar">
        <div class="history-items">
          <span class="history-label">
            <.icon name="hero-clock" class="icon-xs" /> Recent Palettes:
          </span>
          <%= for h <- @visible_swatches do %>
            <button
              type="button"
              phx-click="select-swatch"
              phx-value-swatch={h}
              class="swatches-history-pill"
              aria-pressed={h == @active}
            >
              {h}
            </button>
          <% end %>
        </div>

        <button
          type="button"
          phx-click="clear-swatches-history"
          class="btn-ghost"
          title="Clear palette history"
        >
          <.icon name="hero-trash" class="icon-xs" />
          <span>Clear</span>
        </button>
      </div>
    <% end %>
    """
  end

  defp swatch_entry?(item) when is_binary(item), do: String.contains?(item, ":")
  defp swatch_entry?(_), do: false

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

  @doc """
  Prepends a non-empty term to navigation history, deduplicating and capping at 12 items.
  """
  @spec push_history([String.t()], String.t()) :: [String.t()]
  def push_history(history, term) when is_binary(term) do
    term = String.trim(term)

    if term == "" do
      history
    else
      [term | List.delete(history, term)]
      |> Enum.take(12)
    end
  end

  @doc """
  Updates `:history` in socket assigns and syncs it to browser localStorage (`fengmo_search_history`).
  """
  def record_history(socket, term) when is_binary(term) do
    history = push_history(socket.assigns.history, term)
    socket = Phoenix.Component.assign(socket, :history, history)

    if socket.assigns[:history_restored?] do
      Phoenix.LiveView.push_event(socket, "sync-history", %{
        key: "fengmo_search_history",
        history: history
      })
    else
      socket
    end
  end

  @doc """
  Updates `:swatches_history` in socket assigns and syncs it to browser localStorage (`fengmo_swatches_history`).
  """
  def record_swatches_history(socket, qualified_name) when is_binary(qualified_name) do
    history = push_history(socket.assigns.swatches_history, qualified_name)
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

  defp tab_path("/character", query) when is_binary(query) do
    first_han =
      query
      |> String.graphemes()
      |> Enum.find("", &Regex.match?(~r/\p{Han}/u, &1))

    if first_han == "", do: "/character", else: "/character?#{URI.encode_query(q: first_han)}"
  end

  defp tab_path(base, query) when is_binary(query) do
    trimmed = String.trim(query)
    if trimmed == "", do: base, else: "#{base}?#{URI.encode_query(q: trimmed)}"
  end

  defp tab_path(base, _), do: base
end
