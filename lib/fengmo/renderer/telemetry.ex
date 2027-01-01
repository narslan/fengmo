defmodule Fengmo.Renderer.Telemetry do
  @moduledoc """
  Captures recent `[:fengmo, :renderer, :draw]` measurements in an ETS ring buffer
  for `Fengmo.Renderer.RuntimeStats` and `FengmoWeb.RuntimeDebugLive`.
  """
  @table :fengmo_renderer_measurements
  @max_entries 25

  def attach do
    if :ets.whereis(@table) == :undefined do
      :ets.new(@table, [:ordered_set, :public, :named_table, write_concurrency: true])
    end

    case :telemetry.attach(
           "fengmo-renderer-stats",
           [:fengmo, :renderer, :draw],
           &__MODULE__.handle_event/4,
           nil
         ) do
      :ok -> :ok
      {:error, :already_exists} -> :ok
    end
  end

  def handle_event([:fengmo, :renderer, :draw], _measurements, %{measurement: m}, _config) do
    unless m.label == :runtime_stats do
      key = {-m.timestamp_us, System.unique_integer([:monotonic])}
      :ets.insert(@table, {key, m})
      trim()
    end
  end

  @spec recent(pos_integer()) :: [Blendend.Runtime.Measurement.t()]
  def recent(limit \\ 8) do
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

  @spec clear() :: :ok
  def clear do
    if :ets.whereis(@table) != :undefined do
      :ets.delete_all_objects(@table)
    end

    :ok
  end

  defp trim do
    size = :ets.info(@table, :size)

    if is_integer(size) and size > @max_entries do
      last_key = :ets.last(@table)
      if last_key != :"$end_of_table", do: :ets.delete(@table, last_key)
    end
  end
end
