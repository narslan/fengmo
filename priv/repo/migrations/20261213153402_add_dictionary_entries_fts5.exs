defmodule Fengmo.Repo.Migrations.AddDictionaryEntriesFts5 do
  use Ecto.Migration

  def up do
    # 1. External-content FTS5 table linked to dictionary_entries(id)
    #    porter unicode61 enables English stemming (e.g., "running" matches "run")
    execute """
    CREATE VIRTUAL TABLE dictionary_entries_fts USING fts5(
      definitions,
      content='dictionary_entries',
      content_rowid='id',
      tokenize='porter unicode61'
    );
    """

    # 2. Keep FTS5 synchronized if entries are ever inserted, updated, or deleted
    execute """
    CREATE TRIGGER dictionary_entries_ai AFTER INSERT ON dictionary_entries BEGIN
      INSERT INTO dictionary_entries_fts(rowid, definitions)
      VALUES (new.id, new.definitions);
    END;
    """

    execute """
    CREATE TRIGGER dictionary_entries_ad AFTER DELETE ON dictionary_entries BEGIN
      INSERT INTO dictionary_entries_fts(dictionary_entries_fts, rowid, definitions)
      VALUES ('delete', old.id, old.definitions);
    END;
    """

    execute """
    CREATE TRIGGER dictionary_entries_au AFTER UPDATE ON dictionary_entries BEGIN
      INSERT INTO dictionary_entries_fts(dictionary_entries_fts, rowid, definitions)
      VALUES ('delete', old.id, old.definitions);
      INSERT INTO dictionary_entries_fts(rowid, definitions)
      VALUES (new.id, new.definitions);
    END;
    """

    # 3. Populate the FTS5 index from existing rows in dictionary_entries
    execute "INSERT INTO dictionary_entries_fts(dictionary_entries_fts) VALUES('rebuild');"
  end

  def down do
    execute "DROP TRIGGER IF EXISTS dictionary_entries_au;"
    execute "DROP TRIGGER IF EXISTS dictionary_entries_ad;"
    execute "DROP TRIGGER IF EXISTS dictionary_entries_ai;"
    execute "DROP TABLE IF EXISTS dictionary_entries_fts;"
  end
end
