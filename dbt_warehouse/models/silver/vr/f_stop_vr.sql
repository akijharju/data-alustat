WITH aggregated AS (

  SELECT
    -- Surrogate key for one stop event
    -- Generated from train, date, operator and station
    {{
      dbt_utils.generate_surrogate_key([
        'train_number',
        'departure_date',
        'operator_short_code',
        'station_short_code'
      ])
    }} AS sk_stop,

    -- Grouping keys
    train_number,
    departure_date,
    operator_short_code,
    station_short_code,

    -- Train descriptors (copied for easier grouping in Gold / BI)
    -- ANY_VALUE is safe here because these fields are constant per train
    ANY_VALUE(train_type)     AS train_type,
    ANY_VALUE(train_category) AS train_category,

  
    -- ARRIVAL fields
    -- Pick the arrival values from ARRIVAL rows
    MAX(CASE WHEN event_type = 'ARRIVAL'
             THEN scheduled_time END) AS scheduled_arrival_time,

    MAX(CASE WHEN event_type = 'ARRIVAL'
             THEN actual_time END) AS actual_arrival_time,

    MAX(CASE WHEN event_type = 'ARRIVAL'
             THEN difference_in_minutes END) AS arrival_delay_minutes,

    -- DEPARTURE fields
    -- Pick the departure values from DEPARTURE rows
    MAX(CASE WHEN event_type = 'DEPARTURE'
             THEN scheduled_time END) AS scheduled_departure_time,

    MAX(CASE WHEN event_type = 'DEPARTURE'
             THEN actual_time END) AS actual_departure_time,

    MAX(CASE WHEN event_type = 'DEPARTURE'
             THEN difference_in_minutes END) AS departure_delay_minutes

  FROM {{ ref('vr_timetable') }}

  -- Keep only meaningful passenger stops
  WHERE commercial_stop = TRUE
    AND cancelled = FALSE

  -- Group by train and station to combine arrival + departure
  GROUP BY ALL
)


-- Final output
SELECT *
FROM aggregated