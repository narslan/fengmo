defmodule Fengmo.DictionaryEntry do
  use Ecto.Schema
  import Ecto.Changeset

  schema "dictionary_entries" do
    field(:traditional, :string)
    field(:simplified, :string)
    field(:pinyin, :string)
    field(:pinyin_marked, :string)
    field(:pinyin_plain, :string)
    field(:pinyin_compact, :string, read_after_writes: true)
    field(:definitions, {:array, :string}, default: [])
    field(:frequency, :integer)
  end

  @doc false
  def changeset(entry, attrs) do
    entry
    |> cast(attrs, [
      :traditional,
      :simplified,
      :pinyin,
      :pinyin_marked,
      :pinyin_plain,
      :pinyin_compact,
      :definitions,
      :frequency
    ])
    |> validate_required([:traditional, :simplified, :pinyin, :definitions])
  end
end
