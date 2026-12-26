defmodule FengmoWeb.CharacterLiveTest do
  use FengmoWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Fengmo.Character
  alias Fengmo.Repo

  setup do
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    sample_stroke = "M 100 500 L 900 500 L 900 450 L 100 450 Z"

    Repo.insert!(%Character{
      glyph: "一",
      pinyin: "yī",
      definition: "one",
      strokes: [sample_stroke],
      radicals: ["一"],
      decomposition_pattern: "一"
    })

    Repo.insert!(%Character{
      glyph: "女",
      pinyin: "nǚ",
      definition: "woman",
      strokes: List.duplicate(sample_stroke, 3),
      radicals: ["女"],
      decomposition_pattern: "女"
    })

    Repo.insert!(%Character{
      glyph: "好",
      pinyin: "hǎo",
      definition: "good",
      strokes: List.duplicate(sample_stroke, 6),
      radicals: ["女"],
      decomposition_pattern: "⿰女子"
    })

    :ok
  end

  defp await_render(view, attempts \\ 50) do
    html = render(view)

    still_working? =
      html =~ "Generating calligraphy canvas..." or
        html =~ "Updating..." or
        html =~ "Rendering stroke sequence..."

    if not still_working? or attempts <= 0 do
      html
    else
      Process.sleep(15)
      await_render(view, attempts - 1)
    end
  end

  describe "mount and history restoration" do
    test "renders initial character and restores last saved character from history", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character")

      assert has_element?(view, "#character-code[value='一']")

      render_hook(view, "restore-history", %{
        "key" => "fengmo_character_history",
        "history" => ["学", "好", "一"]
      })

      assert has_element?(view, "#character-code[value='学']")

      assert_push_event(view, "sync-history", %{
        key: "fengmo_character_history",
        history: ["学", "好", "一"]
      })
    end

    test "ignores history events intended for other tabs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character")

      render_hook(view, "restore-history", %{
        "key" => "fengmo_swatches_history",
        "history" => ["fengmo:ink_stone"]
      })

      assert has_element?(view, "#character-code[value='一']")
    end

    test "respects explicit ?q= query parameter over saved history", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character?q=永")

      render_hook(view, "restore-history", %{
        "key" => "fengmo_character_history",
        "history" => ["学", "好"]
      })

      assert has_element?(view, "#character-code[value='永']")
    end
  end

  describe "theme and palette synchronization" do
    test "adopts dark palette on initial mount before theme-changed arrives", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character")

      render_hook(view, "palette-changed", %{"palette" => "fengmo:night_lacquer"})
      render_hook(view, "theme-changed", %{"theme" => "dark"})

      refute_push_event(view, "set-active-palette", %{palette: "fengmo:xuan_paper"})
    end

    test "switches active palette to matching theme fallback when user toggles theme", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/character")

      render_hook(view, "theme-changed", %{"theme" => "light"})
      render_hook(view, "palette-changed", %{"palette" => "fengmo:cako_scroll"})

      # Toggling to dark harmonizes the active palette to fengmo:ink_stone
      render_hook(view, "theme-changed", %{"theme" => "dark"})

      assert_push_event(view, "set-active-palette", %{palette: "fengmo:ink_stone"})
    end

    test "updates character via search input and records history", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character")

      view
      |> form("#character-search-form", character_search_form: %{code: "好"})
      |> render_change()

      assert has_element?(view, "#character-code[value='好']")
    end
  end

  describe "character rendering" do
    test "renders Tianzige PNG, stroke steps, and ancient scripts on mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character")

      html = await_render(view)

      if html =~ ~s(class="alert-error") do
        flunk(
          "Unexpected .alert-error in rendered HTML: #{Regex.run(~r/<div class="alert-error">(.*?)<\/div>/s, html) |> List.last()}"
        )
      end

      assert has_element?(view, "#playground-render-image[src^='data:image/png;base64,']")
      assert has_element?(view, ".badge", "ms")
      assert has_element?(view, ".stroke-grid .stroke-card", "Step 1")
      assert has_element?(view, ".stroke-card img[src^='data:image/png;base64,']")
      assert has_element?(view, ".ancient-strip img[src^='data:image/png;base64,']")
    end

    test "renders multi-stroke character with decomposition component icons", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character?q=好")

      await_render(view)

      assert has_element?(view, "#playground-render-image[src^='data:image/png;base64,']")
      assert has_element?(view, ".badge", "6 Strokes")
      assert has_element?(view, ".stroke-card", "Step 6")

      assert has_element?(
               view,
               ".component-grid .component-icon img[src^='data:image/png;base64,']"
             )
    end

    test "re-renders canvas when clicking a radical or component chip", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character?q=好")
      await_render(view)

      view
      |> element(".component-grid button.component-card", "女")
      |> render_click()

      await_render(view)

      assert has_element?(view, "#character-code[value='女']")
      assert has_element?(view, "#playground-render-image[src^='data:image/png;base64,']")
      assert has_element?(view, ".badge", "3 Strokes")
    end

    test "shows error alert when rendering a character with no stroke data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/character?q=永")

      await_render(view)

      assert has_element?(view, ".alert-error", "No strokes provided")
      refute has_element?(view, "#playground-render-image")
    end

    test "re-renders Tianzige canvas immediately when toggling theme with default palette", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/character")

      render_hook(view, "theme-changed", %{"theme" => "dark"})
      dark_html = await_render(view)

      [_, dark_canvas_src] =
        Regex.run(~r/id="playground-render-image"[^>]+src="([^"]+)"/, dark_html)

      render_hook(view, "theme-changed", %{"theme" => "light"})
      light_html = await_render(view)

      [_, light_canvas_src] =
        Regex.run(~r/id="playground-render-image"[^>]+src="([^"]+)"/, light_html)

      assert dark_canvas_src != light_canvas_src
    end
  end
end
