SELECT
    truck_id,
    operator_id,
    operator_full_name,
    timetable_type,
    MIN(scheduled_time)::TIME AS earliest_stop_time,
    MAX(scheduled_time)::TIME AS latest_stop_time
FROM {{ ref('jaateloauto_timetable') }}
GROUP BY ALL
