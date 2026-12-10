
CREATE TABLE stg_air_raw (
  file_row  NUMBER        CONSTRAINT pk_stg_air_raw PRIMARY KEY,  -- row number in the CSV file
  device   VARCHAR2(60),
  datetime_utc  VARCHAR2(40),
  lat     VARCHAR2(40),
  lon     VARCHAR2(40),
  pm25    VARCHAR2(40),
  speed   VARCHAR2(40),
  tile_id  VARCHAR2(40)
);