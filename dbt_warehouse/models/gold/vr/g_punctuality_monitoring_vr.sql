/*
    CTE: src
    Goal: Pull fact-level fields for aggregation and KPI flags.
*/
WITH src AS (
    SELECT 
        train_number,
        departure_date,
        train_type_code,
        train_type,
        route_name,
        route_stations,
        total_delay_minutes,
        scheduled_arrival_time_local,
        scheduled_arrival_time,
        actual_arrival_time
    FROM {{ ref('f_train_routes_vr') }}
)

/*
    Final gold view (aggregated metrics + time buckets).
*/
SELECT 
    *,
    -- Punctuality flags for KPI calculations.
    CASE WHEN total_delay_minutes > 5 THEN 1 ELSE 0 END as is_late_5min,
    CASE WHEN total_delay_minutes > 15 THEN 1 ELSE 0 END as is_late_15min,
    CASE WHEN total_delay_minutes <= 0 THEN 1 ELSE 0 END as is_early_or_on_time,
    -- Use local scheduled time for hourly profiles (DST-aware).
    date_part('hour', scheduled_arrival_time_local) as arrival_hour,
    -- Day of week (1=Monday, 7=Sunday)
    date_part('isodow', scheduled_arrival_time_local) as arrival_weekday_iso,
    dayname(scheduled_arrival_time_local) as arrival_weekday_name
FROM src
