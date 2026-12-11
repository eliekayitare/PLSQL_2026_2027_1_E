-- Run once as CONFLICT_MONITOR after 01_initial_setup.sql.
CREATE TABLE incidents (
    event_id NUMBER NOT NULL,
    country_id NUMBER NOT NULL,
    event_year NUMBER(4) NOT NULL,
    violence_type NUMBER(1) NOT NULL,
    conflict_name VARCHAR2(500),
    side_a VARCHAR2(500),
    side_b VARCHAR2(500),
    adm_1 VARCHAR2(500),
    adm_2 VARCHAR2(500),
    location_description VARCHAR2(1000),
    latitude NUMBER,
    longitude NUMBER,
    date_start DATE NOT NULL,
    date_end DATE NOT NULL,
    deaths_civilians NUMBER NOT NULL,
    deaths_best NUMBER NOT NULL,
    deaths_low NUMBER NOT NULL,
    deaths_high NUMBER NOT NULL,
    source_article VARCHAR2(4000),
    CONSTRAINT incidents_pk PRIMARY KEY (event_id),
    CONSTRAINT incidents_country_fk FOREIGN KEY (country_id) REFERENCES countries (country_id),
    CONSTRAINT incidents_violence_ck CHECK (violence_type IN (1, 2, 3)),
    CONSTRAINT incidents_dates_ck CHECK (date_end >= date_start),
    CONSTRAINT incidents_deaths_ck CHECK (
        deaths_civilians >= 0 AND deaths_best >= 0 AND deaths_low >= 0 AND deaths_high >= 0
    ),
    CONSTRAINT incidents_lat_ck CHECK (latitude BETWEEN -90 AND 90),
    CONSTRAINT incidents_lon_ck CHECK (longitude BETWEEN -180 AND 180)
);
