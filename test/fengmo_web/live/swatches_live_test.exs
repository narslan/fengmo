defmodule FengmoWeb.SwatchesLiveTest do
  use FengmoWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount and theme-filtered palette catalog" do
    test "defaults to light theme catalog with xuan_paper selected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/swatches")

      assert has_element?(view, "#swatches-name option[selected][value='xuan_paper']")
      assert has_element?(view, "#swatches-name option[value='cako_scroll']")
      refute has_element?(view, "#swatches-name option[value='ink_stone']")
    end

    test "switches catalog and selection when theme changes between light and dark", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/swatches")

      render_hook(view, "theme-changed", %{"theme" => "dark"})

      assert has_element?(view, "#swatches-name option[selected][value='ink_stone']")
      assert has_element?(view, "#swatches-name option[value='night_lacquer']")
      refute has_element?(view, "#swatches-name option[value='xuan_paper']")

      render_hook(view, "theme-changed", %{"theme" => "light"})

      assert has_element?(view, "#swatches-name option[selected][value='xuan_paper']")
    end

    test "preserves stored dark palette when opening /swatches directly in dark mode", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/swatches")

      render_hook(view, "palette-changed", %{"palette" => "fengmo:midnight_indigo"})
      render_hook(view, "theme-changed", %{"theme" => "dark"})

      assert has_element?(view, "#swatches-name option[selected][value='midnight_indigo']")
    end
  end

  describe "palette selection, history badges, and global activation" do
    test "selecting a palette updates form, renders badge history, and applies globally", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/swatches")

      view
      |> form("#swatches-form", swatches: %{name: "cako_scroll"})
      |> render_change()

      assert has_element?(view, "#swatches-name option[selected][value='cako_scroll']")
      assert has_element?(view, ".history-bar button[phx-value-swatch='fengmo:cako_scroll']")

      view
      |> element("button[phx-click='apply-palette']")
      |> render_click()

      assert_push_event(view, "set-active-palette", %{palette: "fengmo:cako_scroll"})
      assert has_element?(view, "button[phx-click='reset-palette']")

      view
      |> element("button[phx-click='reset-palette']")
      |> render_click()

      assert_push_event(view, "set-active-palette", %{palette: nil})
    end

    test "restores saved swatch history up to 5 items without cross-tab leakage", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/swatches")

      render_hook(view, "restore-history", %{
        "key" => "fengmo_swatches_history",
        "history" => [
          "fengmo:tsu_indigo",
          "fengmo:cako_scroll",
          "fengmo:ju_vermilion",
          "fengmo:qing_celadon",
          "fengmo:xuan_paper",
          "fengmo:ink_stone"
        ]
      })

      assert has_element?(view, "#swatches-name option[selected][value='tsu_indigo']")

      assert_push_event(view, "sync-history", %{
        key: "fengmo_swatches_history",
        history: [
          "fengmo:tsu_indigo",
          "fengmo:cako_scroll",
          "fengmo:ju_vermilion",
          "fengmo:qing_celadon",
          "fengmo:xuan_paper"
        ]
      })
    end
  end
end
