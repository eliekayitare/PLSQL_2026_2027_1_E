CREATE TABLE roles (
  role_id   NUMBER        CONSTRAINT pk_roles PRIMARY KEY,
  role_name VARCHAR2(30)  CONSTRAINT nn_roles_name NOT NULL
                          CONSTRAINT uq_roles_name UNIQUE,
  CONSTRAINT ck_roles_name CHECK (role_name IN
    ('REPORTER','WILDLIFE_OFFICER','SAFETY_ANALYST','ADMIN'))
);




CREATE TABLE airports (
  airport_id    VARCHAR2(10)   CONSTRAINT pk_airports PRIMARY KEY,
  airport_name  VARCHAR2(100)  CONSTRAINT nn_airports_name NOT NULL,
  state         VARCHAR2(10),
  faa_region    VARCHAR2(10),
  strike_count  NUMBER(8)      DEFAULT 0
                CONSTRAINT ck_airports_count CHECK (strike_count >= 0),
  risk_flag     VARCHAR2(10)   DEFAULT 'NORMAL'
                CONSTRAINT ck_airports_risk CHECK (risk_flag IN ('NORMAL','HIGH_RISK'))
);




CREATE TABLE app_users (
  user_id          NUMBER        CONSTRAINT pk_app_users PRIMARY KEY,
  username         VARCHAR2(30)  CONSTRAINT nn_users_username NOT NULL
                                 CONSTRAINT uq_users_username UNIQUE,
  full_name        VARCHAR2(100) CONSTRAINT nn_users_fullname NOT NULL,
  role_id          NUMBER        CONSTRAINT nn_users_role NOT NULL
                                 CONSTRAINT fk_users_role REFERENCES roles(role_id),
  home_airport_id  VARCHAR2(10)  CONSTRAINT fk_users_airport REFERENCES airports(airport_id),
  status           VARCHAR2(10)  DEFAULT 'ACTIVE'
                                 CONSTRAINT ck_users_status CHECK (status IN ('ACTIVE','INACTIVE')),
  created_at       DATE          DEFAULT SYSDATE
);





CREATE TABLE operators (
  operator_id    VARCHAR2(10)  CONSTRAINT pk_operators PRIMARY KEY,
  operator_name  VARCHAR2(60)  CONSTRAINT nn_operators_name NOT NULL
);

CREATE TABLE aircraft_types (
  aircraft_type_id  NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_aircraft_types PRIMARY KEY,
  aircraft_name     VARCHAR2(40) CONSTRAINT nn_ac_name NOT NULL
                                 CONSTRAINT uq_ac_name UNIQUE,
  ac_class          VARCHAR2(1),
  ac_mass           NUMBER(1)    CONSTRAINT ck_ac_mass CHECK (ac_mass BETWEEN 1 AND 5),
  engine_type       VARCHAR2(1),
  num_engines       NUMBER(1)
);

CREATE TABLE species (
  species_id    VARCHAR2(10)  CONSTRAINT pk_species PRIMARY KEY,
  species_name  VARCHAR2(100) CONSTRAINT nn_species_name NOT NULL,
  size_class    VARCHAR2(10)  CONSTRAINT ck_species_size CHECK (size_class IN ('Small','Medium','Large')),
  on_watchlist  CHAR(1)       DEFAULT 'N'
                              CONSTRAINT ck_species_watch CHECK (on_watchlist IN ('Y','N'))
);

CREATE TABLE flight_phases (
  phase_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_flight_phases PRIMARY KEY,
  phase_name  VARCHAR2(20) CONSTRAINT nn_phase_name NOT NULL
                           CONSTRAINT uq_phase_name UNIQUE
);

CREATE TABLE damage_levels (
  damage_code  VARCHAR2(2)  CONSTRAINT pk_damage_levels PRIMARY KEY,
  description  VARCHAR2(50) CONSTRAINT nn_damage_desc NOT NULL,
  is_damaging  CHAR(1)      CONSTRAINT ck_damage_flag CHECK (is_damaging IN ('Y','N'))
);

CREATE TABLE aircraft_parts (
  part_code  VARCHAR2(10) CONSTRAINT pk_aircraft_parts PRIMARY KEY,
  part_name  VARCHAR2(40) CONSTRAINT nn_part_name NOT NULL
);







CREATE TABLE strikes (
    strike_id         NUMBER(10)    CONSTRAINT pk_strikes PRIMARY KEY,
    strike_date       DATE          CONSTRAINT nn_strikes_date NOT NULL,
    strike_time       VARCHAR2(5),
    time_of_day       VARCHAR2(10)  CONSTRAINT ck_strikes_tod
                                    CHECK (time_of_day IN ('Dawn','Day','Dusk','Night')),
    airport_id        VARCHAR2(10)  CONSTRAINT nn_strikes_airport NOT NULL
                                    CONSTRAINT fk_strikes_airport REFERENCES airports(airport_id),
    operator_id       VARCHAR2(10)  CONSTRAINT fk_strikes_operator REFERENCES operators(operator_id),
    aircraft_type_id  NUMBER        CONSTRAINT nn_strikes_aircraft NOT NULL
                                    CONSTRAINT fk_strikes_aircraft REFERENCES aircraft_types(aircraft_type_id),
    species_id        VARCHAR2(10)  CONSTRAINT nn_strikes_species NOT NULL
                                    CONSTRAINT fk_strikes_species REFERENCES species(species_id),
    phase_id          NUMBER        CONSTRAINT fk_strikes_phase REFERENCES flight_phases(phase_id),
    damage_code       VARCHAR2(2)   CONSTRAINT fk_strikes_damage REFERENCES damage_levels(damage_code),
    height_ft         NUMBER(6)     CONSTRAINT ck_strikes_height CHECK (height_ft >= 0),
    speed_kts         NUMBER(4)     CONSTRAINT ck_strikes_speed  CHECK (speed_kts >= 0),
    distance_nm       NUMBER(8,2),
    sky               VARCHAR2(20),
    precipitation     VARCHAR2(50),
    num_struck_min    NUMBER(4),
    num_struck_max    NUMBER(4),
    cost_repairs      NUMBER(15,2)  CONSTRAINT ck_strikes_cost CHECK (cost_repairs >= 0),
    nr_injuries       NUMBER(4),
    nr_fatalities     NUMBER(4),
    status            VARCHAR2(25)  DEFAULT 'PENDING_REVIEW'
                                    CONSTRAINT ck_strikes_status
                                    CHECK (status IN ('PENDING_REVIEW','NEEDS_ANALYST_REVIEW','REVIEWED','CLOSED')),
    reported_by       NUMBER        CONSTRAINT fk_strikes_reporter REFERENCES app_users(user_id),
    source            VARCHAR2(40),
    created_at        DATE          DEFAULT SYSDATE,
    CONSTRAINT ck_strikes_struck CHECK (num_struck_min <= num_struck_max)
);









CREATE TABLE strike_parts (
    strike_id     NUMBER(10)   CONSTRAINT fk_parts_strike REFERENCES strikes(strike_id),
    part_code     VARCHAR2(10) CONSTRAINT fk_parts_part REFERENCES aircraft_parts(part_code),
    was_struck    CHAR(1) DEFAULT 'N' CONSTRAINT ck_parts_struck   CHECK (was_struck   IN ('Y','N')),
    was_damaged   CHAR(1) DEFAULT 'N' CONSTRAINT ck_parts_damaged  CHECK (was_damaged  IN ('Y','N')),
    was_ingested  CHAR(1) DEFAULT 'N' CONSTRAINT ck_parts_ingested CHECK (was_ingested IN ('Y','N')),
    CONSTRAINT pk_strike_parts PRIMARY KEY (strike_id, part_code)
);

CREATE TABLE officer_actions (
    action_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_officer_actions PRIMARY KEY,
    strike_id    NUMBER(10)     CONSTRAINT nn_actions_strike NOT NULL
                                CONSTRAINT fk_actions_strike REFERENCES strikes(strike_id),
    user_id      NUMBER         CONSTRAINT nn_actions_user NOT NULL
                                CONSTRAINT fk_actions_user REFERENCES app_users(user_id),
    action_text  VARCHAR2(500)  CONSTRAINT nn_actions_text NOT NULL,
    action_date  DATE DEFAULT SYSDATE
);

CREATE TABLE risk_alerts (
    alert_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_risk_alerts PRIMARY KEY,
    airport_id   VARCHAR2(10)   CONSTRAINT nn_alerts_airport NOT NULL
                                CONSTRAINT fk_alerts_airport REFERENCES airports(airport_id),
    strike_id    NUMBER(10)     CONSTRAINT fk_alerts_strike REFERENCES strikes(strike_id),
    alert_type   VARCHAR2(30)   CONSTRAINT ck_alerts_type
                                CHECK (alert_type IN ('HIGH_RISK_AIRPORT','WATCHLIST_SPECIES','FORECAST_HIGH')),
    message      VARCHAR2(300)  CONSTRAINT nn_alerts_msg NOT NULL,
    status       VARCHAR2(10) DEFAULT 'OPEN' CONSTRAINT ck_alerts_status CHECK (status IN ('OPEN','CLOSED')),
    created_at   DATE DEFAULT SYSDATE
);

CREATE TABLE strike_predictions (
    prediction_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_predictions PRIMARY KEY,
    airport_id       VARCHAR2(10) CONSTRAINT fk_pred_airport REFERENCES airports(airport_id),
    target_month     DATE         CONSTRAINT nn_pred_month NOT NULL,
    method           VARCHAR2(20) CONSTRAINT ck_pred_method CHECK (method IN ('MOVING_AVG','REGRESSION')),
    predicted_count  NUMBER(8,1)  CONSTRAINT nn_pred_count NOT NULL,
    actual_count     NUMBER(8),
    created_at       DATE DEFAULT SYSDATE
);

CREATE TABLE audit_log (
    audit_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit_log PRIMARY KEY,
    app_user     VARCHAR2(30),
    db_user      VARCHAR2(30) DEFAULT USER,
    action       VARCHAR2(20)  CONSTRAINT nn_audit_action NOT NULL,
    table_name   VARCHAR2(30)  CONSTRAINT nn_audit_table NOT NULL,
    record_id    VARCHAR2(30),
    old_value    VARCHAR2(500),
    new_value    VARCHAR2(500),
    changed_at   TIMESTAMP DEFAULT SYSTIMESTAMP
);









SELECT table_name,
       COUNT(CASE WHEN constraint_type='P' THEN 1 END) pk,
       COUNT(CASE WHEN constraint_type='R' THEN 1 END) fk,
       COUNT(CASE WHEN constraint_type='C' THEN 1 END) chk
FROM user_constraints GROUP BY table_name ORDER BY table_name;