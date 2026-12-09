-- =====================================================================
-- 02_staging.sql  (run as RSAMS)
-- STAGING LAYER of the big-data pipeline.
--   EXT_*  external tables: Oracle reads the raw DfT CSV files in place
--          (directory RSAMS_DATA_DIR) - nothing is converted or trusted yet.
--   STG_*  heap staging tables: a raw, all-VARCHAR2 copy of the CSV plus the
--          source line number, so PKG_ETL can BULK COLLECT / validate / FORALL
--          into the production tables and report the exact bad line.
-- Generated from the CSV headers so the column lists match the files exactly.
-- =====================================================================

-- ---------------------------------------------------------------------
-- COLLISIONS  (collisions_2025.csv)
-- ---------------------------------------------------------------------
CREATE TABLE ext_collisions (
  collision_index                                  VARCHAR2(100),
  collision_year                                   VARCHAR2(100),
  collision_ref_no                                 VARCHAR2(100),
  location_easting_osgr                            VARCHAR2(100),
  location_northing_osgr                           VARCHAR2(100),
  longitude                                        VARCHAR2(100),
  latitude                                         VARCHAR2(100),
  police_force                                     VARCHAR2(100),
  collision_severity                               VARCHAR2(100),
  number_of_vehicles                               VARCHAR2(100),
  number_of_casualties                             VARCHAR2(100),
  date_txt                                         VARCHAR2(100),
  day_of_week                                      VARCHAR2(100),
  time_txt                                         VARCHAR2(100),
  local_authority_district                         VARCHAR2(100),
  local_authority_ons_district                     VARCHAR2(100),
  local_authority_highway                          VARCHAR2(100),
  local_authority_highway_current                  VARCHAR2(100),
  first_road_class                                 VARCHAR2(100),
  first_road_number                                VARCHAR2(100),
  road_type                                        VARCHAR2(100),
  speed_limit                                      VARCHAR2(100),
  junction_detail_historic                         VARCHAR2(100),
  junction_detail                                  VARCHAR2(100),
  junction_control                                 VARCHAR2(100),
  second_road_class                                VARCHAR2(100),
  second_road_number                               VARCHAR2(100),
  pedestrian_crossing_human_control_historic       VARCHAR2(100),
  pedestrian_crossing_physical_facilities_historic VARCHAR2(100),
  pedestrian_crossing                              VARCHAR2(100),
  light_conditions                                 VARCHAR2(100),
  weather_conditions                               VARCHAR2(100),
  road_surface_conditions                          VARCHAR2(100),
  special_conditions_at_site                       VARCHAR2(100),
  carriageway_hazards_historic                     VARCHAR2(100),
  carriageway_hazards                              VARCHAR2(100),
  urban_or_rural_area                              VARCHAR2(100),
  did_police_officer_attend_scene_of_accident      VARCHAR2(100),
  trunk_road_flag                                  VARCHAR2(100),
  lsoa_of_accident_location                        VARCHAR2(100),
  enhanced_severity_collision                      VARCHAR2(100),
  collision_injury_based                           VARCHAR2(100),
  collision_adjusted_severity_serious              VARCHAR2(100),
  collision_adjusted_severity_slight               VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY rsams_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0A'
    SKIP 1
    BADFILE rsams_data_dir:'ext_collisions.bad'
    LOGFILE rsams_data_dir:'ext_collisions.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LRTRIM
    MISSING FIELD VALUES ARE NULL
    (
      collision_index CHAR(100),
      collision_year CHAR(100),
      collision_ref_no CHAR(100),
      location_easting_osgr CHAR(100),
      location_northing_osgr CHAR(100),
      longitude CHAR(100),
      latitude CHAR(100),
      police_force CHAR(100),
      collision_severity CHAR(100),
      number_of_vehicles CHAR(100),
      number_of_casualties CHAR(100),
      date_txt CHAR(100),
      day_of_week CHAR(100),
      time_txt CHAR(100),
      local_authority_district CHAR(100),
      local_authority_ons_district CHAR(100),
      local_authority_highway CHAR(100),
      local_authority_highway_current CHAR(100),
      first_road_class CHAR(100),
      first_road_number CHAR(100),
      road_type CHAR(100),
      speed_limit CHAR(100),
      junction_detail_historic CHAR(100),
      junction_detail CHAR(100),
      junction_control CHAR(100),
      second_road_class CHAR(100),
      second_road_number CHAR(100),
      pedestrian_crossing_human_control_historic CHAR(100),
      pedestrian_crossing_physical_facilities_historic CHAR(100),
      pedestrian_crossing CHAR(100),
      light_conditions CHAR(100),
      weather_conditions CHAR(100),
      road_surface_conditions CHAR(100),
      special_conditions_at_site CHAR(100),
      carriageway_hazards_historic CHAR(100),
      carriageway_hazards CHAR(100),
      urban_or_rural_area CHAR(100),
      did_police_officer_attend_scene_of_accident CHAR(100),
      trunk_road_flag CHAR(100),
      lsoa_of_accident_location CHAR(100),
      enhanced_severity_collision CHAR(100),
      collision_injury_based CHAR(100),
      collision_adjusted_severity_serious CHAR(100),
      collision_adjusted_severity_slight CHAR(100)
    )
  )
  LOCATION ('collisions_2025.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE stg_collisions (
  stg_line                                          NUMBER,
  collision_index                                  VARCHAR2(100),
  collision_year                                   VARCHAR2(100),
  collision_ref_no                                 VARCHAR2(100),
  location_easting_osgr                            VARCHAR2(100),
  location_northing_osgr                           VARCHAR2(100),
  longitude                                        VARCHAR2(100),
  latitude                                         VARCHAR2(100),
  police_force                                     VARCHAR2(100),
  collision_severity                               VARCHAR2(100),
  number_of_vehicles                               VARCHAR2(100),
  number_of_casualties                             VARCHAR2(100),
  date_txt                                         VARCHAR2(100),
  day_of_week                                      VARCHAR2(100),
  time_txt                                         VARCHAR2(100),
  local_authority_district                         VARCHAR2(100),
  local_authority_ons_district                     VARCHAR2(100),
  local_authority_highway                          VARCHAR2(100),
  local_authority_highway_current                  VARCHAR2(100),
  first_road_class                                 VARCHAR2(100),
  first_road_number                                VARCHAR2(100),
  road_type                                        VARCHAR2(100),
  speed_limit                                      VARCHAR2(100),
  junction_detail_historic                         VARCHAR2(100),
  junction_detail                                  VARCHAR2(100),
  junction_control                                 VARCHAR2(100),
  second_road_class                                VARCHAR2(100),
  second_road_number                               VARCHAR2(100),
  pedestrian_crossing_human_control_historic       VARCHAR2(100),
  pedestrian_crossing_physical_facilities_historic VARCHAR2(100),
  pedestrian_crossing                              VARCHAR2(100),
  light_conditions                                 VARCHAR2(100),
  weather_conditions                               VARCHAR2(100),
  road_surface_conditions                          VARCHAR2(100),
  special_conditions_at_site                       VARCHAR2(100),
  carriageway_hazards_historic                     VARCHAR2(100),
  carriageway_hazards                              VARCHAR2(100),
  urban_or_rural_area                              VARCHAR2(100),
  did_police_officer_attend_scene_of_accident      VARCHAR2(100),
  trunk_road_flag                                  VARCHAR2(100),
  lsoa_of_accident_location                        VARCHAR2(100),
  enhanced_severity_collision                      VARCHAR2(100),
  collision_injury_based                           VARCHAR2(100),
  collision_adjusted_severity_serious              VARCHAR2(100),
  collision_adjusted_severity_slight               VARCHAR2(100)
);

-- ---------------------------------------------------------------------
-- VEHICLES  (vehicles_2025.csv)
-- ---------------------------------------------------------------------
CREATE TABLE ext_vehicles (
  collision_index                           VARCHAR2(100),
  collision_year                            VARCHAR2(100),
  collision_ref_no                          VARCHAR2(100),
  vehicle_reference                         VARCHAR2(100),
  vehicle_type                              VARCHAR2(100),
  towing_and_articulation                   VARCHAR2(100),
  vehicle_manoeuvre_historic                VARCHAR2(100),
  vehicle_manoeuvre                         VARCHAR2(100),
  vehicle_direction_from                    VARCHAR2(100),
  vehicle_direction_to                      VARCHAR2(100),
  vehicle_location_restricted_lane_historic VARCHAR2(100),
  vehicle_location_restricted_lane          VARCHAR2(100),
  junction_location                         VARCHAR2(100),
  skidding_and_overturning                  VARCHAR2(100),
  hit_object_in_carriageway                 VARCHAR2(100),
  vehicle_leaving_carriageway               VARCHAR2(100),
  hit_object_off_carriageway                VARCHAR2(100),
  first_point_of_impact                     VARCHAR2(100),
  vehicle_left_hand_drive                   VARCHAR2(100),
  journey_purpose_of_driver_historic        VARCHAR2(100),
  journey_purpose_of_driver                 VARCHAR2(100),
  sex_of_driver                             VARCHAR2(100),
  age_of_driver                             VARCHAR2(100),
  age_band_of_driver                        VARCHAR2(100),
  engine_capacity_cc                        VARCHAR2(100),
  propulsion_code                           VARCHAR2(100),
  age_of_vehicle                            VARCHAR2(100),
  generic_make_model                        VARCHAR2(100),
  driver_imd_decile                         VARCHAR2(100),
  lsoa_of_driver                            VARCHAR2(100),
  escooter_flag                             VARCHAR2(100),
  driver_distance_banding                   VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY rsams_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0A'
    SKIP 1
    BADFILE rsams_data_dir:'ext_vehicles.bad'
    LOGFILE rsams_data_dir:'ext_vehicles.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LRTRIM
    MISSING FIELD VALUES ARE NULL
    (
      collision_index CHAR(100),
      collision_year CHAR(100),
      collision_ref_no CHAR(100),
      vehicle_reference CHAR(100),
      vehicle_type CHAR(100),
      towing_and_articulation CHAR(100),
      vehicle_manoeuvre_historic CHAR(100),
      vehicle_manoeuvre CHAR(100),
      vehicle_direction_from CHAR(100),
      vehicle_direction_to CHAR(100),
      vehicle_location_restricted_lane_historic CHAR(100),
      vehicle_location_restricted_lane CHAR(100),
      junction_location CHAR(100),
      skidding_and_overturning CHAR(100),
      hit_object_in_carriageway CHAR(100),
      vehicle_leaving_carriageway CHAR(100),
      hit_object_off_carriageway CHAR(100),
      first_point_of_impact CHAR(100),
      vehicle_left_hand_drive CHAR(100),
      journey_purpose_of_driver_historic CHAR(100),
      journey_purpose_of_driver CHAR(100),
      sex_of_driver CHAR(100),
      age_of_driver CHAR(100),
      age_band_of_driver CHAR(100),
      engine_capacity_cc CHAR(100),
      propulsion_code CHAR(100),
      age_of_vehicle CHAR(100),
      generic_make_model CHAR(100),
      driver_imd_decile CHAR(100),
      lsoa_of_driver CHAR(100),
      escooter_flag CHAR(100),
      driver_distance_banding CHAR(100)
    )
  )
  LOCATION ('vehicles_2025.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE stg_vehicles (
  stg_line                                   NUMBER,
  collision_index                           VARCHAR2(100),
  collision_year                            VARCHAR2(100),
  collision_ref_no                          VARCHAR2(100),
  vehicle_reference                         VARCHAR2(100),
  vehicle_type                              VARCHAR2(100),
  towing_and_articulation                   VARCHAR2(100),
  vehicle_manoeuvre_historic                VARCHAR2(100),
  vehicle_manoeuvre                         VARCHAR2(100),
  vehicle_direction_from                    VARCHAR2(100),
  vehicle_direction_to                      VARCHAR2(100),
  vehicle_location_restricted_lane_historic VARCHAR2(100),
  vehicle_location_restricted_lane          VARCHAR2(100),
  junction_location                         VARCHAR2(100),
  skidding_and_overturning                  VARCHAR2(100),
  hit_object_in_carriageway                 VARCHAR2(100),
  vehicle_leaving_carriageway               VARCHAR2(100),
  hit_object_off_carriageway                VARCHAR2(100),
  first_point_of_impact                     VARCHAR2(100),
  vehicle_left_hand_drive                   VARCHAR2(100),
  journey_purpose_of_driver_historic        VARCHAR2(100),
  journey_purpose_of_driver                 VARCHAR2(100),
  sex_of_driver                             VARCHAR2(100),
  age_of_driver                             VARCHAR2(100),
  age_band_of_driver                        VARCHAR2(100),
  engine_capacity_cc                        VARCHAR2(100),
  propulsion_code                           VARCHAR2(100),
  age_of_vehicle                            VARCHAR2(100),
  generic_make_model                        VARCHAR2(100),
  driver_imd_decile                         VARCHAR2(100),
  lsoa_of_driver                            VARCHAR2(100),
  escooter_flag                             VARCHAR2(100),
  driver_distance_banding                   VARCHAR2(100)
);

-- ---------------------------------------------------------------------
-- CASUALTIES  (casualties_2025.csv)
-- ---------------------------------------------------------------------
CREATE TABLE ext_casualties (
  collision_index                    VARCHAR2(100),
  collision_year                     VARCHAR2(100),
  collision_ref_no                   VARCHAR2(100),
  vehicle_reference                  VARCHAR2(100),
  casualty_reference                 VARCHAR2(100),
  casualty_class                     VARCHAR2(100),
  sex_of_casualty                    VARCHAR2(100),
  age_of_casualty                    VARCHAR2(100),
  age_band_of_casualty               VARCHAR2(100),
  casualty_severity                  VARCHAR2(100),
  pedestrian_location                VARCHAR2(100),
  pedestrian_movement                VARCHAR2(100),
  car_passenger                      VARCHAR2(100),
  bus_or_coach_passenger             VARCHAR2(100),
  pedestrian_road_maintenance_worker VARCHAR2(100),
  casualty_type                      VARCHAR2(100),
  casualty_imd_decile                VARCHAR2(100),
  lsoa_of_casualty                   VARCHAR2(100),
  enhanced_casualty_severity         VARCHAR2(100),
  casualty_injury_based              VARCHAR2(100),
  casualty_adjusted_severity_serious VARCHAR2(100),
  casualty_adjusted_severity_slight  VARCHAR2(100),
  casualty_distance_banding          VARCHAR2(100),
  escooter_flag                      VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY rsams_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0A'
    SKIP 1
    BADFILE rsams_data_dir:'ext_casualties.bad'
    LOGFILE rsams_data_dir:'ext_casualties.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LRTRIM
    MISSING FIELD VALUES ARE NULL
    (
      collision_index CHAR(100),
      collision_year CHAR(100),
      collision_ref_no CHAR(100),
      vehicle_reference CHAR(100),
      casualty_reference CHAR(100),
      casualty_class CHAR(100),
      sex_of_casualty CHAR(100),
      age_of_casualty CHAR(100),
      age_band_of_casualty CHAR(100),
      casualty_severity CHAR(100),
      pedestrian_location CHAR(100),
      pedestrian_movement CHAR(100),
      car_passenger CHAR(100),
      bus_or_coach_passenger CHAR(100),
      pedestrian_road_maintenance_worker CHAR(100),
      casualty_type CHAR(100),
      casualty_imd_decile CHAR(100),
      lsoa_of_casualty CHAR(100),
      enhanced_casualty_severity CHAR(100),
      casualty_injury_based CHAR(100),
      casualty_adjusted_severity_serious CHAR(100),
      casualty_adjusted_severity_slight CHAR(100),
      casualty_distance_banding CHAR(100),
      escooter_flag CHAR(100)
    )
  )
  LOCATION ('casualties_2025.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE stg_casualties (
  stg_line                            NUMBER,
  collision_index                    VARCHAR2(100),
  collision_year                     VARCHAR2(100),
  collision_ref_no                   VARCHAR2(100),
  vehicle_reference                  VARCHAR2(100),
  casualty_reference                 VARCHAR2(100),
  casualty_class                     VARCHAR2(100),
  sex_of_casualty                    VARCHAR2(100),
  age_of_casualty                    VARCHAR2(100),
  age_band_of_casualty               VARCHAR2(100),
  casualty_severity                  VARCHAR2(100),
  pedestrian_location                VARCHAR2(100),
  pedestrian_movement                VARCHAR2(100),
  car_passenger                      VARCHAR2(100),
  bus_or_coach_passenger             VARCHAR2(100),
  pedestrian_road_maintenance_worker VARCHAR2(100),
  casualty_type                      VARCHAR2(100),
  casualty_imd_decile                VARCHAR2(100),
  lsoa_of_casualty                   VARCHAR2(100),
  enhanced_casualty_severity         VARCHAR2(100),
  casualty_injury_based              VARCHAR2(100),
  casualty_adjusted_severity_serious VARCHAR2(100),
  casualty_adjusted_severity_slight  VARCHAR2(100),
  casualty_distance_banding          VARCHAR2(100),
  escooter_flag                      VARCHAR2(100)
);
