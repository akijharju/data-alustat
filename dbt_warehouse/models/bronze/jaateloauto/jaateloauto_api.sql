WITH jaateloauto AS(
  SELECT *
  FROM read_json(
    '../data/lake/staging/jaateloauto/*/*.json',
    format='newline_delimited',
    columns={
    "truckId": 'SMALLINT',
    "departureDate": 'DATE',
    "operatorId": 'INT',
    "operatorFullname": 'STRING',
    "runningCurrently": 'BOOLEAN',
    "version": 'BIGINT',
    "timetableType": 'STRING',
    "timetableRows": 'JSON[]'
    })
  ),

surrogate_key_added AS (
  SELECT 
  {{ dbt_utils.generate_surrogate_key(
    ['truckId', 'departureDate', 'operatorId']
  )  }} as sk_jaateloauto,
  *
  FROM jaateloauto
)

SELECT *
FROM surrogate_key_added