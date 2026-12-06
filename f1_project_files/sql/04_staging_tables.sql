CREATE TABLE stg_circuits (
    circuit_id VARCHAR2(20), circuit_ref VARCHAR2(60), name VARCHAR2(150),
    location VARCHAR2(100), country VARCHAR2(60), lat VARCHAR2(30),
    lng VARCHAR2(30), alt VARCHAR2(30), url VARCHAR2(500)
);

CREATE TABLE stg_constructors (
    constructor_id VARCHAR2(20), constructor_ref VARCHAR2(60), name VARCHAR2(150),
    nationality VARCHAR2(50), url VARCHAR2(500)
);

CREATE TABLE stg_drivers (
    driver_id VARCHAR2(20), driver_ref VARCHAR2(60), driver_number VARCHAR2(20),
    code VARCHAR2(20), forename VARCHAR2(100), surname VARCHAR2(100),
    dob VARCHAR2(30), nationality VARCHAR2(50), url VARCHAR2(500)
);

CREATE TABLE stg_seasons (
    season_year VARCHAR2(10), url VARCHAR2(500)
);

CREATE TABLE stg_status (
    status_id VARCHAR2(10), status VARCHAR2(100)
);

CREATE TABLE stg_races (
    race_id VARCHAR2(20), season_year VARCHAR2(10), round_no VARCHAR2(10),
    circuit_id VARCHAR2(20), race_name VARCHAR2(150), race_date VARCHAR2(30),
    race_time VARCHAR2(30), url VARCHAR2(500)
);

CREATE TABLE stg_results (
    result_id VARCHAR2(20), race_id VARCHAR2(20), driver_id VARCHAR2(20),
    constructor_id VARCHAR2(20), car_number VARCHAR2(20), grid VARCHAR2(20),
    finish_position VARCHAR2(20), position_text VARCHAR2(20), position_order VARCHAR2(20),
    points VARCHAR2(20), laps_completed VARCHAR2(20), result_time VARCHAR2(30),
    milliseconds VARCHAR2(30), fastest_lap VARCHAR2(20), fastest_lap_rank VARCHAR2(20),
    fastest_lap_time VARCHAR2(30), fastest_lap_speed VARCHAR2(30), status_id VARCHAR2(20)
);

CREATE TABLE stg_pit_stops (
    race_id VARCHAR2(20), driver_id VARCHAR2(20), stop_no VARCHAR2(10),
    lap VARCHAR2(10), stop_time VARCHAR2(20), duration_txt VARCHAR2(30),
    duration_ms VARCHAR2(20)
);
