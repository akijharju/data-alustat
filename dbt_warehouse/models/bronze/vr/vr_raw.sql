/*
    CTE: vr
    Goal: Load raw JSON files from the staging lake into a typed table.
*/
WITH vr AS (
  SELECT *
  FROM read_json(
    -- Read daily API dumps from the staging lake.
    '../data/lake/staging/vr/*/live_trains.json',
    columns = {
      -- Train-level fields (top-level)
      "trainNumber":        'INT',
      "departureDate":      'DATE',
      "trainType":          'STRING',
      "trainCategory":      'STRING',
      "operatorShortCode":  'STRING',
      "commuterLineID":     'STRING',
      "runningCurrently":   'BOOLEAN',
      "cancelled":          'BOOLEAN',
      "version":            'BIGINT',

      -- Keep nested events raw for later expansion in silver models.
      "timeTableRows":      'JSON[]'
    }
  )
),

/*
    CTE: surrogate_key_added
    Goal: Create a stable technical key for downstream joins.
*/
surrogate_key_added AS (
  SELECT
    -- Stable technical key for joins downstream.
    {{ dbt_utils.generate_surrogate_key(
      ['trainNumber', 'departureDate', 'operatorShortCode']
    ) }} AS sk_vr_train,
    *
  FROM vr
)

SELECT *
FROM surrogate_key_added
