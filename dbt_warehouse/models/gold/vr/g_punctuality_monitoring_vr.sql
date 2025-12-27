WITH src AS (
    SELECT 
        f.train_number,
        d.date_day as departure_date,
        t.description,       -- Renamed later
        t.train_type_code,   -- Keep original
        r.route_name,
        
        f.total_delay_minutes,
        f.scheduled_arrival_time_local,
        f.scheduled_arrival_time,
        f.actual_arrival_time,
        f.route_stations
    FROM {{ ref('f_train_routes_vr') }} f
    LEFT JOIN {{ ref('d_date_vr') }} d ON f.sk_date = d.sk_date
    LEFT JOIN {{ ref('d_train_type_vr') }} t ON f.sk_train_type = t.sk_train_type
    LEFT JOIN {{ ref('d_route_vr') }} r ON f.sk_route = r.sk_route
),

enriched AS (
    SELECT
        train_number,
        departure_date,
        -- Use the human-readable description (e.g. InterCity) for grouping
        description as train_type,
        -- Keep code available if needed for debugging or advanced filtering later
        train_type_code,
        train_type_code,
        route_name,
        route_stations,
        total_delay_minutes,
        scheduled_arrival_time_local,
        scheduled_arrival_time,
        actual_arrival_time,

        -- Punctuality Flags
        CASE WHEN total_delay_minutes > 5 THEN 1 ELSE 0 END as is_late_5min,
        CASE WHEN total_delay_minutes > 15 THEN 1 ELSE 0 END as is_late_15min,
        CASE WHEN total_delay_minutes <= 0 THEN 1 ELSE 0 END as is_early_or_on_time,

    FROM src
)

SELECT 
    *,
    -- Use the local scheduled time for correctly hourly profile (handles DST)
    date_part('hour', scheduled_arrival_time_local) as arrival_hour,
    
    -- Day of week (1=Monday, 7=Sunday)
    date_part('isodow', scheduled_arrival_time_local) as arrival_weekday_iso,
    dayname(scheduled_arrival_time_local) as arrival_weekday_name
FROM enriched
