defmodule FengmoWeb.DictionaryLiveTest do
  use FengmoWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Fengmo.DictionaryEntry
  alias Fengmo.Repo

  setup do
    Repo.insert!(%DictionaryEntry{
      simplified: "一",
      traditional: "一",
      pinyin: "yi1",
      pinyin_plain: "yi",
      pinyin_marked: "yī",
      definitions: ["one", "1", "single", "a (article)"],
      frequency: 1
    })

    Repo.insert!(%DictionaryEntry{
      simplified: "一起",
      traditional: "一起",
      pinyin: "yi1 qi3",
      pinyin_plain: "yi qi",
      pinyin_marked: "yī qǐ",
      definitions: ["together", "in the same place"],
      frequency: 200
    })

    Repo.insert!(%DictionaryEntry{
      simplified: "蛋糕",
      traditional: "蛋糕",
      pinyin: "dan4 gao1",
      pinyin_plain: "dan gao",
      pinyin_marked: "dàn gāo",
      definitions: ["cake"],
      frequency: 1500
    })

    Repo.insert!(%DictionaryEntry{
      simplified: "钟",
      traditional: "鐘",
      pinyin: "zhong1",
      pinyin_plain: "zhong",
      pinyin_marked: "zhōng",
      definitions: ["clock", "o'clock", "time as measured in hours and minutes"],
      frequency: 800
    })

    :ok
  end

  defp await_cards_render(view, prev_html \\ nil, attempts \\ 40) do
    html = render(view)
    has_png? = html =~ "data:image/png;base64,"
    changed? = is_nil(prev_html) or html != prev_html

    if (has_png? and changed?) or attempts <= 0 do
      html
    else
      Process.sleep(15)
      await_cards_render(view, prev_html, attempts - 1)
    end
  end

  describe "mount and history restoration" do
    test "renders initial query and restores last saved search from history", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dictionary")

      assert has_element?(view, "#dictionary-code[value='一']")

      render_hook(view, "restore-history", %{
        "key" => "fengmo_dictionary_history",
        "history" => ["蛋糕", "一起", "一"]
      })

      assert has_element?(view, "#dictionary-code[value='蛋糕']")

      assert_push_event(view, "sync-history", %{
        key: "fengmo_dictionary_history",
        history: ["蛋糕", "一起", "一"]
      })
    end

    test "ignores history events intended for other tabs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dictionary")

      render_hook(view, "restore-history", %{
        "key" => "fengmo_character_history",
        "history" => ["好", "学"]
      })

      assert has_element?(view, "#dictionary-code[value='一']")
    end

    test "respects explicit ?q= query parameter over saved history", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dictionary?q=钟")

      render_hook(view, "restore-history", %{
        "key" => "fengmo_dictionary_history",
        "history" => ["蛋糕", "一起"]
      })

      assert has_element?(view, "#dictionary-code[value='钟']")
    end
  end

  describe "theme and palette synchronization" do
    test "harmonizes light palette to dark default when user toggles dark theme", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dictionary")

      render_hook(view, "theme-changed", %{"theme" => "light"})
      render_hook(view, "palette-changed", %{"palette" => "fengmo:cako_scroll"})

      render_hook(view, "theme-changed", %{"theme" => "dark"})

      assert_push_event(view, "set-active-palette", %{palette: "fengmo:ink_stone"})
    end

    test "adopts stored dark palette on initial mount without overwriting it", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dictionary")

      render_hook(view, "palette-changed", %{"palette" => "fengmo:night_lacquer"})
      render_hook(view, "theme-changed", %{"theme" => "dark"})

      refute_push_event(view, "set-active-palette", %{palette: "fengmo:xuan_paper"})
    end
  end

  describe "Blend2D card rendering and search behavior" do
    test "renders Blend2D PNG cards for both dictionary entries and compounds on Han query", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/dictionary")

      await_cards_render(view)

      assert has_element?(
               view,
               ".dict-entry-card-btn.has-canvas img[src^='data:image/png;base64,']"
             )

      assert has_element?(view, ".compound-card-canvas img[src^='data:image/png;base64,']")
      assert has_element?(view, ".badge", "2 matches")
    end

    test "renders entry cards for English queries while skipping compound cards", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dictionary")
      await_cards_render(view)

      view
      |> form("#dictionary-search-form", character_search_form: %{code: "cake"})
      |> render_change()

      await_cards_render(view)

      assert has_element?(
               view,
               ".dict-entry-card-btn.has-canvas img[src^='data:image/png;base64,']"
             )

      refute has_element?(view, ".compound-card-canvas")

      assert has_element?(
               view,
               ".empty-state",
               "Enter a Chinese character or word to render compound cards."
             )
    end

    test "navigates and updates cards when clicking a compound card or definition card", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/dictionary")
      await_cards_render(view)

      view
      |> element("button.compound-card-canvas[phx-value-glyph='一起']")
      |> render_click()

      assert_patch(view, ~p"/dictionary?#{[q: "一起"]}")
      assert has_element?(view, "#dictionary-code[value='一起']")

      await_cards_render(view)
      assert has_element?(view, "button.dict-entry-card-btn.has-canvas[phx-value-glyph='一起']")
    end

    test "discards stale render messages when a newer query supersedes an in-flight render", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/dictionary")
      await_cards_render(view)

      stale_ref = make_ref()

      send(
        view.pid,
        {:dictionary_cards_rendered, stale_ref, %{-999 => "STALE_ENTRY"},
         %{-999 => "STALE_COMPOUND"}}
      )

      html = render(view)
      refute html =~ "STALE_ENTRY"
      refute html =~ "STALE_COMPOUND"
    end

    test "renders Traditional Chinese fallback glyphs and stroke inspection links cleanly", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/dictionary?#{[q: "钟"]}")

      await_cards_render(view)

      assert has_element?(
               view,
               ".dict-entry-card-btn.has-canvas img[src^='data:image/png;base64,']"
             )

      assert has_element?(view, ".entry-actions .char-stroke-link", "钟")
      assert has_element?(view, ".entry-actions .char-stroke-link", "鐘")
    end

    test "re-renders entry and compound PNG cards immediately when toggling theme with default palette",
         %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dictionary")

      render_hook(view, "theme-changed", %{"theme" => "dark"})
      dark_html = await_cards_render(view)

      [_, dark_entry_src] =
        Regex.run(~r/id="dict-entry-\d+".*?<img[^>]+src="([^"]+)"/s, dark_html)

      [_, dark_compound_src] =
        Regex.run(~r/id="compound-card-\d+".*?<img[^>]+src="([^"]+)"/s, dark_html)

      render_hook(view, "theme-changed", %{"theme" => "light"})
      light_html = await_cards_render(view, dark_html)

      [_, light_entry_src] =
        Regex.run(~r/id="dict-entry-\d+".*?<img[^>]+src="([^"]+)"/s, light_html)

      [_, light_compound_src] =
        Regex.run(~r/id="compound-card-\d+".*?<img[^>]+src="([^"]+)"/s, light_html)

      assert dark_entry_src != light_entry_src
      assert dark_compound_src != light_compound_src
    end
  end
end
