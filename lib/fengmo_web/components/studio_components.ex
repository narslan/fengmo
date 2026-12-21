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
            <.icon name="hero-clock" class="icon-xs" />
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
            <.icon name="hero-clock" class="icon-xs" />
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
  defp default_history_key(_), do: "fengmo_character_history"

  defp tab_path("/character", _query, _active_tab), do: "/character"
  defp tab_path("/dictionary", _query, _active_tab), do: "/dictionary"
  defp tab_path(base, _query, _active_tab), do: base
end
