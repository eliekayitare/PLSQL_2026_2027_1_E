SET SERVEROUTPUT ON SIZE UNLIMITED

-- RIDER
EXEC pkg_app.help('rider_jean');
EXEC pkg_app.station_status('rider_jean', '30200');
-- R3: second rental refused
EXEC pkg_app.rent_bike('rider_jean', '30200');
EXEC pkg_app.rent_bike('rider_jean', '30200');
EXEC pkg_app.return_bike('rider_jean', '30200');
EXEC pkg_app.return_bike('rider_jean', '31101');
EXEC pkg_app.my_trips('rider_jean');
-- R6: a rider cannot change capacity
EXEC pkg_app.change_capacity('rider_jean', '30200', 30);
-- R1: an inactive account can do nothing
EXEC pkg_app.rent_bike('rider_old', '30200');
-- TECHNICIAN
EXEC pkg_app.help('tech_aline');
EXEC pkg_app.repair_history('tech_aline');

-- MANAGER
EXEC pkg_app.report_busiest_stations('mgr_nicolas', 5);
EXEC pkg_app.report_load('mgr_nicolas');
EXEC pkg_app.report_peak_hours('mgr_nicolas');
EXEC pkg_app.report_member_vs_casual('mgr_nicolas');
EXEC pkg_app.report_stations_running_low('mgr_nicolas', 5);
EXEC pkg_app.report_ride_length('mgr_nicolas');
EXEC pkg_app.report_forecast('mgr_nicolas', 5);
EXEC pkg_app.open_alerts('mgr_nicolas');