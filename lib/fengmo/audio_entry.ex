defmodule Fengmo.Dictionary.AudioEntry do
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: integer() | nil,
          term: String.t() | nil,
          source: String.t() | nil,
          rel_path: String.t() | nil,
          speaker: String.t() | nil,
          quality: String.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "audio_entries" do
    field :term, :string
    field :source, :string
    field :rel_path, :string
    field :speaker, :string
    field :quality, :string

    timestamps(type: :utc_datetime)
  end

  @required_fields [:term, :source, :rel_path]
  @optional_fields [:speaker, :quality]

  def changeset(audio_entry, attrs) do
    audio_entry
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> unique_constraint([:term, :source])
  end
end
