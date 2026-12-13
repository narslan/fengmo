defmodule Fengmo.Character do
  use Ecto.Schema
  import Ecto.Changeset

  schema "characters" do
    field(:glyph, :string)
    field(:pinyin, :string)
    field(:decomposition_pattern, :string)
    field(:etymology, :string)
    field(:radicals, {:array, :string})
    field(:definition, :string)
    field(:strokes, {:array, :string}, default: [])
  end

  def changeset(character, attrs) do
    character
    |> cast(attrs, [
      :glyph,
      :pinyin,
      :decomposition_pattern,
      :etymology,
      :radicals,
      :definition,
      :strokes
    ])
    |> validate_required([:glyph])
    # Protects database from sentences, while keeping room for complex glyph combinations
    |> validate_glyph_length()
  end

  defp validate_glyph_length(changeset) do
    validate_change(changeset, :glyph, fn :glyph, glyph ->
      if String.length(glyph) <= 2 do
        []
      else
        [glyph: "must be a single character, stroke, or radical"]
      end
    end)
  end
end
