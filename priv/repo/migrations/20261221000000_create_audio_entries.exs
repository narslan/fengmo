defmodule Fengmo.Repo.Migrations.CreateAudioEntries do
  use Ecto.Migration

  def change do
    create table(:audio_entries) do
      add :term, :string, null: false
      add :source, :string, null: false
      add :rel_path, :string, null: false
      add :speaker, :string
      add :quality, :string

      timestamps(type: :utc_datetime)
    end

    create index(:audio_entries, [:term])
    create unique_index(:audio_entries, [:term, :source])
  end
end
