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

    @max_entries 200

  @doc """
  Groups recent measurements by renderer `:label`, returning a list of maps sorted
  by most recent activity, each containing `:label`, `:count`, `:sum`, and `:avg`.
  """
  @spec grouped_stats(pos_integer()) :: [map()]
  def grouped_stats(limit \\ 8) do
    @max_entries
    |> recent()

    |> Enum.group_by(&(&1.label || :unnamed))
    |> Enum.map(fn {label, items} ->
      count = length(items)
      latest_ts = items |> Enum.map(& &1.timestamp_us) |> Enum.max()

      sum_us = Enum.sum(Enum.map(items, & &1.duration_us))
      sum_vm = Enum.sum(Enum.map(items, & &1.deltas.vm_used))
      sum_jit = Enum.sum(Enum.map(items, & &1.deltas.dynamic_pipeline_count))

      %{
        label: label,
        count: count,
        latest_ts: latest_ts,
        sum: %{
          duration_ms: Float.round(sum_us / 1_000.0, 2),
          vm_used: sum_vm,
          jit: sum_jit
        },
        avg: %{
          duration_ms: Float.round(sum_us / count / 1_000.0, 2),
          vm_used: round(sum_vm / count),
          jit: round(sum_jit / count)
        }
      }
    end)
    |> Enum.sort_by(& &1.latest_ts, :desc)
    |> Enum.take(limit)
  end

end
