WITH helper AS(
SELECT
    date_trunc('week', stop.scheduled_departure_time) as week_monday,
    truck.truck_id,
    truck.operator_full_name,
    CASE WHEN
        stop.departure_delay_minutes > 0 THEN stop.departure_delay_minutes
        ELSE 0
    END as departure_lateness
FROM {{ ref('f_stop') }} AS stop
    LEFT JOIN {{ ref('d_truck') }} AS truck ON stop.truck_id = truck.truck_id
)

SELECT
    week_monday,
    truck_id,
    operator_full_name,
    SUM(departure_lateness) as total_departure_lateness,
    quantile_cont(departure_lateness, 0.5) as p50_departure_lateness,
    quantile_cont(departure_lateness, 0.9) as p90_departure_lateness
FROM helper
GROUP BY ALL