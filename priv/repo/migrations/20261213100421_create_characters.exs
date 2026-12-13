defmodule Fengmo.Repo.Migrations.CreateCharacters do
  use Ecto.Migration

  def change do
    create table(:characters) do
      add :glyph, :string, null: false
      add :pinyin, :string
      add :decomposition_pattern, :string
      add :etymology, :text
      add :radicals, {:array, :string}, default: []
      add :definition, :text
      add :strokes, {:array, :string}, default: []
    end

    create unique_index(:characters, [:glyph])
  end
end
