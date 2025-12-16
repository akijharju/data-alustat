-- Minimal VR timetable table for the research goal:
-- station-based + time-based punctuality, with train type included.
-- Keep only fields needed for delay and grouping.

WITH unnested AS (
  SELECT
    -- Train identifiers and grouping fields
    sk_vr_train,
    trainNumber       AS train_number,
    departureDate     AS departure_date,
    operatorShortCode AS operator_short_code,
    trainType         AS train_type,
    trainCategory     AS train_category,

    -- Unnest timetable rows: one row per station event
    UNNEST(timeTableRows) AS timetable_row

  FROM {{ ref('vr_raw') }}
),

defined AS (
  SELECT
    * EXCLUDE (timetable_row),

    -- Station and event type (ARRIVAL/DEPARTURE)
    json_extract_string(timetable_row, '$.stationShortCode') AS station_short_code,
    json_extract_string(timetable_row, '$.type')             AS event_type,

    -- Flags needed for filtering/quality
    json_extract_string(timetable_row, '$.commercialStop')::BOOLEAN AS commercial_stop,
    json_extract_string(timetable_row, '$.cancelled')::BOOLEAN      AS cancelled,

    -- Times needed for punctuality calculations
    json_extract_string(timetable_row, '$.scheduledTime')::TIMESTAMP AS scheduled_time,
    json_extract_string(timetable_row, '$.actualTime')::TIMESTAMP    AS actual_time,

    -- Delay provided by API (typed)
    json_extract_string(timetable_row, '$.differenceInMinutes')::INT AS difference_in_minutes

  FROM unnested
)

SELECT
  -- Technical key for one timetable event row
  {{ dbt_utils.generate_surrogate_key(
    ['sk_vr_train', 'station_short_code', 'event_type', 'scheduled_time']
  ) }} AS sk_vr_timetable,

  -- Output columns (minimal set)
  train_number,
  departure_date,
  operator_short_code,
  train_type,
  train_category,

  station_short_code,
  event_type,
  commercial_stop,
  cancelled,

  scheduled_time,
  actual_time,
  difference_in_minutes

FROM defined
