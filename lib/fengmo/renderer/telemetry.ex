defmodule Fengmo.Renderer.Telemetry do
  @moduledoc """
  Captures recent `[:fengmo, :renderer, :draw]` measurements in an ETS ring buffer
  so `Fengmo.Renderer.RuntimeStats` can display live render metrics.
  """
  @table :fengmo_renderer_measurements
  @max_entries 20

  def attach do
    if :ets.whereis(@table) == :undefined do
      :ets.new(@table, [:ordered_set, :public, :named_table, write_concurrency: true])
    end

    :telemetry.attach(
      "fengmo-renderer-stats",
      [:fengmo, :renderer, :draw],
      &__MODULE__.handle_event/4,
      nil
    )
  end

  def handle_event([:fengmo, :renderer, :draw], _measurements, %{measurement: m}, _config) do
    # Avoid recording RuntimeStats rendering itself unless desired
    unless m.label == :runtime_stats do
      key = {-m.timestamp_us, System.unique_integer([:monotonic])}
      :ets.insert(@table, {key, m})
      trim()
    end
  end

  @doc "Returns the most recent `limit` `%Blendend.Runtime.Measurement{}` structs."
  @spec recent(pos_integer()) :: [Blendend.Runtime.Measurement.t()]
  def recent(limit \\ 6) do
    case :ets.whereis(@table) do
      :undefined ->
        []

      _ ->
        @table
        |> :ets.tab2list()
        |> Enum.take(limit)
        |> Enum.map(&elem(&1, 1))
    end
  end

  defp trim do
    size = :ets.info(@table, :size)

    if is_integer(size) and size > @max_entries do
      last_key = :ets.last(@table)
      if last_key != :"$end_of_table", do: :ets.delete(@table, last_key)
    end
  end
end
