defmodule Fengmo.Repo.Migrations.CreateDictionaryEntries do
  use Ecto.Migration

  def up do
    create table(:dictionary_entries) do
      add :traditional, :string, null: false
      add :simplified, :string, null: false
      add :pinyin, :string, null: false
      add :pinyin_marked, :string
      add :pinyin_plain, :string
      add :definitions, {:array, :string}, null: false, default: []
      add :frequency, :integer
    end

    execute """
    ALTER TABLE dictionary_entries
    ADD COLUMN pinyin_compact TEXT
    GENERATED ALWAYS AS (lower(replace(pinyin_plain, ' ', ''))) STORED;
    """

    create index(:dictionary_entries, [:simplified])
    create index(:dictionary_entries, [:traditional])
    create index(:dictionary_entries, [:pinyin])
    create index(:dictionary_entries, [:pinyin_plain])
    create index(:dictionary_entries, [:pinyin_compact])
    create index(:dictionary_entries, [:frequency])
  end

  def down do
    drop table(:dictionary_entries)
  end
end
