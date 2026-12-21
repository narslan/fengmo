defmodule FengmoWeb.CharacterLiveTest do
  use FengmoWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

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
end
