WITH unnested as (
SELECT
  sk_jaateloauto,
  truckId as truck_id,
  departureDate as departure_date,
  operatorId as operator_id,
  operatorFullname as operator_full_name,
  -- runningCurrently as running_currently,
  -- "version" as json_timestamp,
  timetableType as timetable_type,
  unnest(timetableRows) as timetable_row
FROM {{ ref('jaateloauto_api') }}
),

defined AS (
  SELECT
    * EXCLUDE (timetable_row),
  
    -- String fields
    json_extract_string(timetable_row, '$.stopName') as stop_name,
    json_extract_string(timetable_row, '$.stop_direction') as stop_direction,
  
    -- Typed fields
    json_extract_string(timetable_row, '$.stopId')::INT as stop_id,
    json_extract_string(timetable_row, '$.scheduledTime')::DATETIME as scheduled_time,
    json_extract_string(timetable_row, '$.actualTime')::DATETIME as actual_time,
    json_extract_string(timetable_row, '$.differenceInMinutes')::INT as difference_in_minutes,
  
    -- Nested fields
    json_extract_string(timetable_row, '$.latenessCauses')::JSON[] as lateness_causes,

  FROM unnested
)

SELECT
  {{ dbt_utils.generate_surrogate_key(
    ['sk_jaateloauto', 'stop_id', 'stop_direction']
  ) }} as sk_jaateloauto_timetable,
  * EXCLUDE (sk_jaateloauto)
FROM defined