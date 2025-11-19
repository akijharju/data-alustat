WITH aggregated AS (
  SELECT 
    -- CONCAT_WS('|', truck_id, departure_date, operator_id, stop_id) as sk_stop,
    {{ 
      dbt_utils.generate_surrogate_key(['truck_id', 'departure_date', 'operator_id', 'stop_id'])
    }} as sk_stop,
    truck_id,
    MAX(CASE WHEN stop_direction = 'ARRIVAL' THEN scheduled_time END) AS scheduled_arrival_time,
    MAX(CASE WHEN stop_direction = 'ARRIVAL' THEN actual_time END) AS actual_arrival_time,
    MAX(CASE WHEN stop_direction = 'ARRIVAL' THEN difference_in_minutes END) AS arrival_delay_minutes,
  
    MAX(CASE WHEN stop_direction = 'DEPARTURE' THEN scheduled_time END) AS scheduled_departure_time,
    MAX(CASE WHEN stop_direction = 'DEPARTURE' THEN actual_time END) AS actual_departure_time,
    MAX(CASE WHEN stop_direction = 'DEPARTURE' THEN difference_in_minutes END) AS departure_delay_minutes,
    list_distinct(flatten(LIST(lateness_causes))) as unique_lateness_causes
  FROM {{ ref('jaateloauto_timetable') }}
  GROUP BY 1, 2
)

SELECT
    * EXCLUDE (unique_lateness_causes),
    ARRAY_TO_STRING(
        unique_lateness_causes ->> '$[*].latenessName', 
        ', '
    ) as lateness_causes
FROM aggregated