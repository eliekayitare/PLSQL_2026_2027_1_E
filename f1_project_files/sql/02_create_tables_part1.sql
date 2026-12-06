CREATE TABLE roles (
    role_id      NUMBER(2)     CONSTRAINT pk_roles PRIMARY KEY,
    role_name    VARCHAR2(30)  CONSTRAINT nn_roles_name NOT NULL
                               CONSTRAINT uq_roles_name UNIQUE,
    description  VARCHAR2(200)
);

CREATE TABLE constructors (
    constructor_id   NUMBER(6)     CONSTRAINT pk_constructors PRIMARY KEY,
    constructor_ref  VARCHAR2(60)  CONSTRAINT nn_cons_ref NOT NULL
                                   CONSTRAINT uq_cons_ref UNIQUE,
    name             VARCHAR2(100) CONSTRAINT nn_cons_name NOT NULL,
    nationality      VARCHAR2(50),
    url              VARCHAR2(300)
);

CREATE TABLE app_users (
    user_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_app_users PRIMARY KEY,
    username        VARCHAR2(50)  CONSTRAINT nn_users_username NOT NULL
                                  CONSTRAINT uq_users_username UNIQUE,
    full_name       VARCHAR2(100) CONSTRAINT nn_users_fullname NOT NULL,
    role_id         NUMBER(2)     CONSTRAINT nn_users_role NOT NULL
                                  CONSTRAINT fk_users_role REFERENCES roles (role_id),
    constructor_id  NUMBER(6)     CONSTRAINT fk_users_cons REFERENCES constructors (constructor_id),
    account_status  VARCHAR2(10)  DEFAULT 'ACTIVE' CONSTRAINT nn_users_status NOT NULL
                                  CONSTRAINT ck_users_status CHECK (account_status IN ('ACTIVE', 'INACTIVE')),
    created_at      TIMESTAMP     DEFAULT SYSTIMESTAMP
);

CREATE TABLE circuits (
    circuit_id            NUMBER(4)     CONSTRAINT pk_circuits PRIMARY KEY,
    circuit_ref           VARCHAR2(60)  CONSTRAINT nn_circ_ref NOT NULL
                                        CONSTRAINT uq_circ_ref UNIQUE,
    name                  VARCHAR2(120) CONSTRAINT nn_circ_name NOT NULL,
    location              VARCHAR2(100),
    country               VARCHAR2(60),
    lat                   NUMBER(9,6),
    lng                   NUMBER(9,6),
    alt                   NUMBER(7,2),
    url                   VARCHAR2(300),
    risk_status           VARCHAR2(10)  DEFAULT 'NORMAL' CONSTRAINT nn_circ_risk NOT NULL
                                        CONSTRAINT ck_circ_risk CHECK (risk_status IN ('NORMAL', 'HIGH_RISK')),
    certification_status  VARCHAR2(10)  DEFAULT 'APPROVED' CONSTRAINT nn_circ_cert NOT NULL
                                        CONSTRAINT ck_circ_cert CHECK (certification_status IN ('PENDING', 'APPROVED', 'SUSPENDED'))
);

CREATE TABLE seasons (
    season_year  NUMBER(4)  CONSTRAINT pk_seasons PRIMARY KEY,
    url          VARCHAR2(300),
    is_locked    CHAR(1)    DEFAULT 'N' CONSTRAINT nn_seasons_lock NOT NULL
                            CONSTRAINT ck_seasons_lock CHECK (is_locked IN ('Y', 'N'))
);

CREATE TABLE races (
    race_id      NUMBER(5)     CONSTRAINT pk_races PRIMARY KEY,
    season_year  NUMBER(4)     CONSTRAINT nn_races_year NOT NULL
                               CONSTRAINT fk_races_season REFERENCES seasons (season_year),
    round_no     NUMBER(2)     CONSTRAINT nn_races_round NOT NULL,
    circuit_id   NUMBER(4)     CONSTRAINT nn_races_circuit NOT NULL
                               CONSTRAINT fk_races_circuit REFERENCES circuits (circuit_id),
    race_name    VARCHAR2(100) CONSTRAINT nn_races_name NOT NULL,
    race_date    DATE          CONSTRAINT nn_races_date NOT NULL,
    race_time    VARCHAR2(10),
    url          VARCHAR2(300),
    CONSTRAINT uq_races_year_round UNIQUE (season_year, round_no)
);

CREATE TABLE drivers (
    driver_id      NUMBER(5)     CONSTRAINT pk_drivers PRIMARY KEY,
    driver_ref     VARCHAR2(60)  CONSTRAINT nn_drv_ref NOT NULL
                                 CONSTRAINT uq_drv_ref UNIQUE,
    driver_number  NUMBER(3),
    code           VARCHAR2(3),
    forename       VARCHAR2(60)  CONSTRAINT nn_drv_fore NOT NULL,
    surname        VARCHAR2(60)  CONSTRAINT nn_drv_sur NOT NULL,
    dob            DATE,
    nationality    VARCHAR2(50),
    url            VARCHAR2(300)
);

CREATE TABLE status_codes (
    status_id        NUMBER(3)    CONSTRAINT pk_status_codes PRIMARY KEY,
    status           VARCHAR2(60) CONSTRAINT nn_status_name NOT NULL,
    status_category  VARCHAR2(20) DEFAULT 'OTHER' CONSTRAINT nn_status_cat NOT NULL
                                  CONSTRAINT ck_status_cat CHECK (status_category IN
                                  ('FINISHED', 'LAPPED', 'COLLISION', 'ENGINE', 'GEARBOX',
                                   'BRAKES', 'SUSPENSION', 'OTHER_MECHANICAL', 'OTHER'))
);

CREATE TABLE race_results (
    result_id         NUMBER(6)     CONSTRAINT pk_race_results PRIMARY KEY,
    race_id           NUMBER(5)     CONSTRAINT nn_res_race NOT NULL
                                    CONSTRAINT fk_res_race REFERENCES races (race_id),
    driver_id         NUMBER(5)     CONSTRAINT nn_res_driver NOT NULL
                                    CONSTRAINT fk_res_driver REFERENCES drivers (driver_id),
    constructor_id    NUMBER(6)     CONSTRAINT nn_res_cons NOT NULL
                                    CONSTRAINT fk_res_cons REFERENCES constructors (constructor_id),
    car_number        NUMBER(3),
    grid              NUMBER(3),
    finish_position   NUMBER(3),
    position_text     VARCHAR2(5),
    position_order    NUMBER(3)     CONSTRAINT nn_res_order NOT NULL,
    points            NUMBER(5,2),
    laps_completed    NUMBER(4),
    result_time       VARCHAR2(20),
    milliseconds      NUMBER(12),
    fastest_lap       NUMBER(4),
    fastest_lap_rank  NUMBER(3),
    fastest_lap_time  VARCHAR2(15),
    fastest_lap_speed NUMBER(7,3),
    status_id         NUMBER(3)     CONSTRAINT nn_res_status NOT NULL
                                    CONSTRAINT fk_res_status REFERENCES status_codes (status_id),
    team_limit_flag   CHAR(1)       DEFAULT 'N' CONSTRAINT nn_res_flag NOT NULL
                                    CONSTRAINT ck_res_flag CHECK (team_limit_flag IN ('Y', 'N'))
);

CREATE TABLE pit_stops (
    race_id      NUMBER(5)    CONSTRAINT fk_pit_race REFERENCES races (race_id),
    driver_id    NUMBER(5)    CONSTRAINT fk_pit_driver REFERENCES drivers (driver_id),
    stop_no      NUMBER(2),
    lap          NUMBER(3)    CONSTRAINT nn_pit_lap NOT NULL,
    stop_time    VARCHAR2(10),
    duration_txt VARCHAR2(15),
    duration_ms  NUMBER(10),
    CONSTRAINT pk_pit_stops PRIMARY KEY (race_id, driver_id, stop_no)
);

SELECT table_name FROM user_tables ORDER BY table_name;
