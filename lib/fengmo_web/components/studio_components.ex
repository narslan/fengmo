defmodule SishengWeb.StudioComponents do
  @moduledoc """
  Shared header, tab navigation, search form, and history bar components
  across Character Studio, CC-CEDICT Dictionary, and Voice & Pitch Studio.
  """
  use SishengWeb, :html

  attr :active_tab, :atom, required: true, values: [:character, :dictionary, :pitch]
  attr :query, :string, default: nil
  attr :title, :string, default: "词书 Cishu"
  attr :subtitle, :string, default: "Cishu • Chinese Character Interface"
  attr :description, :string, default: nil

  slot :inner_block

  def studio_header(assigns) do
    ~H"""
    <div
      id="studio-header"
      phx-hook="SearchHistory"
      class="mb-1 border-slate-200/80 bg-white/90 p-6 backdrop-blur dark:border-slate-800 dark:bg-slate-900/80"
    >
      <div class="mb-1 border-slate-200/80 bg-white/90 p-6 backdrop-blur dark:border-slate-800 dark:bg-slate-900/80">
        <div class="flex flex-row md:flex-row md:justify-between">
          <h1 class="text-2xl font-bold tracking-tight text-slate-900 dark:text-slate-100">
            {@title}
          </h1>
          <nav
            aria-label="Studio sections"
            class="mt-5 flex flex-wrap gap-2 border-b border-slate-200 pb-3 dark:border-slate-800"
          >
            <.link
              navigate={tab_path("/character", @query)}
              class={tab_classes(@active_tab == :character)}
            >
              <.icon name="hero-pencil-square" class="size-4" />
              <span>Characters (字形 • Strokes & Radicals)</span>
            </.link>

            <.link
              navigate={tab_path("/dictionary", @query)}
              class={tab_classes(@active_tab == :dictionary)}
            >
              <.icon name="hero-book-open" class="size-4" />
              <span>CC-CEDICT Dictionary (词典 • Definitions)</span>
            </.link>

            <.link
              navigate={~p"/pitch"}
              class={tab_classes(@active_tab == :pitch)}
            >
              <.icon name="hero-microphone" class="size-4" />
              <span>Voice & Pitch(声调)</span>
            </.link>
          </nav>

          <div class="flex items-center gap-4">
            <Layouts.theme_toggle />
          </div>
        </div>

        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  attr :history, :list, required: true
  attr :active, :string, required: true

  def search_history_bar(assigns) do
    ~H"""
    <%= if length(@history) > 1 do %>
      <div class="mt-4 flex flex-wrap items-center justify-between gap-2 pt-1">
        <div class="flex flex-wrap items-center gap-1.5">
          <span class="mr-1 flex items-center gap-1 text-xs font-semibold uppercase tracking-wider text-slate-400 dark:text-slate-500">
            <.icon name="hero-clock" class="size-3.5 text-emerald-600" /> History:
          </span>
          <%= for h <- @history do %>
            <button
              type="button"
              phx-click="select-glyph"
              phx-value-glyph={h}
              class={[
                "inline-flex items-center rounded-lg border px-2.5 py-1 text-xs font-medium transition hover:scale-105",
                if(@active == h,
                  do:
                    "border-emerald-500 bg-emerald-50 font-bold text-emerald-700 dark:border-emerald-600 dark:bg-emerald-950/60 dark:text-emerald-300",
                  else:
                    "border-slate-200 bg-slate-50 text-slate-700 hover:border-slate-300 hover:bg-slate-100 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200"
                )
              ]}
            >
              {h}
            </button>
          <% end %>
        </div>

        <button
          type="button"
          phx-click="clear-history"
          title="Clear navigation history"
          class="inline-flex items-center gap-1 text-xs text-slate-400 transition hover:text-slate-600 dark:hover:text-slate-300"
        >
          <.icon name="hero-trash" class="size-3.5" />
          <span>Clear</span>
        </button>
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
    <.form
      for={@form}
      id={@id}
      phx-change="code-change"
      class="mt-4"
    >
      <div class="relative">
        <div class="pointer-events-none absolute inset-y-0 left-0 flex items-center pl-3.5 text-slate-400">
          <%= if @loading do %>
            <.icon name="hero-arrow-path" class="size-5 animate-spin text-emerald-600" />
          <% else %>
            <.icon name="hero-magnifying-glass" class="size-5" />
          <% end %>
        </div>
        <.input
          field={@form[:code]}
          id={@input_id}
          type="text"
          phx-debounce="300"
          placeholder={@placeholder}
          class="w-full rounded-xl border border-slate-300 bg-slate-50/50 py-3.5 pl-11 pr-4 text-base font-medium shadow-inner transition focus:border-emerald-500 focus:bg-white focus:outline-none focus:ring-2 focus:ring-emerald-200 dark:border-slate-700 dark:bg-slate-950/60 dark:text-slate-100 dark:focus:border-emerald-500 dark:focus:bg-slate-900 dark:focus:ring-emerald-900"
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
  Updates `:history` in socket assigns and syncs it to browser localStorage.
  """
  def record_history(socket, term) when is_binary(term) do
    history = push_history(socket.assigns.history, term)
    socket = Phoenix.Component.assign(socket, :history, history)

    if socket.assigns[:history_restored?] do
      Phoenix.LiveView.push_event(socket, "sync-history", %{history: history})
    else
      socket
    end
  end

  defp tab_path(base, query) when is_binary(query) do
    trimmed = String.trim(query)
    if trimmed == "", do: base, else: "#{base}?#{URI.encode_query(q: trimmed)}"
  end

  defp tab_path(base, _), do: base

  defp tab_classes(true) do
    "inline-flex items-center gap-2 rounded-xl border border-emerald-500 bg-emerald-50 px-4 py-2 text-xs font-semibold text-emerald-700 shadow-xs dark:border-emerald-600 dark:bg-emerald-950/60 dark:text-emerald-300"
  end

  defp tab_classes(false) do
    "inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-slate-50 px-4 py-2 text-xs font-semibold text-slate-600 transition hover:border-emerald-300 hover:bg-emerald-50/60 hover:text-emerald-700 dark:border-slate-700 dark:bg-slate-800/80 dark:text-slate-300 dark:hover:border-emerald-700 dark:hover:text-emerald-300"
  end
end
