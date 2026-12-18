-- Evidence loads this whole table into the browser, so keep only the
-- stations offered in the route tool (pages/vr/commuter.md) and the
-- columns it uses. The full table has every station pair.
select
    train_number,
    train_type_code,
    departure_date,
    from_station,
    to_station,
    scheduled_departure,
    scheduled_arrival,
    departure_delay_minutes,
    stops_in_between,
    late_departure_5min,
    late_departure_15min
from dev_silver_vr.f_commuter_routes_vr
where from_station in ('HKI', 'TPE', 'SK', 'OL', 'TKU', 'JY', 'LH')
  and to_station in ('HKI', 'TPE', 'SK', 'OL', 'TKU', 'JY', 'LH')
