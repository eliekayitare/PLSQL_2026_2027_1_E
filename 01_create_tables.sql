-- =====================================================================
-- AIRSURE - 12 TABLES PRINCIPALES (COMPATIBLE TOUTES VERSIONS ORACLE)
-- =====================================================================

-- 1. REGIONS
CREATE TABLE regions (
    region_id     NUMBER        NOT NULL,
    region_code   VARCHAR2(20)  NOT NULL,
    region_name   VARCHAR2(100) NOT NULL,
    country_name  VARCHAR2(100) DEFAULT 'Rwanda' NOT NULL,
    CONSTRAINT pk_regions PRIMARY KEY (region_id),
    CONSTRAINT uq_regions_code UNIQUE (region_code)
);

-- 2. ZONES
CREATE TABLE zones (
    zone_id       NUMBER        NOT NULL,
    region_id     NUMBER        NOT NULL,
    zone_name     VARCHAR2(120) NOT NULL,
    zone_type     VARCHAR2(30)  DEFAULT 'URBAN' NOT NULL,
    latitude      NUMBER(9,6),
    longitude     NUMBER(9,6),
    CONSTRAINT pk_zones PRIMARY KEY (zone_id),
    CONSTRAINT fk_zones_region FOREIGN KEY (region_id) REFERENCES regions (region_id),
    CONSTRAINT ck_zones_type CHECK (zone_type IN ('URBAN', 'SUBURBAN', 'INDUSTRIAL', 'RURAL')),
    CONSTRAINT ck_zones_lat CHECK (latitude IS NULL OR (latitude >= -90 AND latitude <= 90)),
    CONSTRAINT ck_zones_lon CHECK (longitude IS NULL OR (longitude >= -180 AND longitude <= 180))
);

-- 3. STATIONS
CREATE TABLE stations (
    station_id    NUMBER        NOT NULL,
    zone_id       NUMBER        NOT NULL,
    station_code  VARCHAR2(30)  NOT NULL,
    station_name  VARCHAR2(120) NOT NULL,
    status        VARCHAR2(20)  DEFAULT 'ACTIVE' NOT NULL,
    installed_at  DATE          DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_stations PRIMARY KEY (station_id),
    CONSTRAINT fk_stations_zone FOREIGN KEY (zone_id) REFERENCES zones (zone_id),
    CONSTRAINT uq_stations_code UNIQUE (station_code),
    CONSTRAINT ck_stations_status CHECK (status IN ('ACTIVE', 'MAINTENANCE', 'INACTIVE'))
);

-- 4. POLLUTANTS
CREATE TABLE pollutants (
    pollutant_id    NUMBER        NOT NULL,
    pollutant_code  VARCHAR2(20)  NOT NULL,
    pollutant_name  VARCHAR2(100) NOT NULL,
    warn_threshold  NUMBER(10,2)  NOT NULL,
    crit_threshold  NUMBER(10,2)  NOT NULL,
    max_physical    NUMBER(10,2)  NOT NULL,
    CONSTRAINT pk_pollutants PRIMARY KEY (pollutant_id),
    CONSTRAINT uq_pollutants_code UNIQUE (pollutant_code),
    CONSTRAINT ck_pollutants_thresholds CHECK (
        warn_threshold >= 0
        AND crit_threshold > warn_threshold
        AND max_physical >= crit_threshold
    )
);

-- 5. UNITS
CREATE TABLE units (
    unit_id      NUMBER       NOT NULL,
    unit_symbol  VARCHAR2(20) NOT NULL,
    unit_name    VARCHAR2(60) NOT NULL,
    CONSTRAINT pk_units PRIMARY KEY (unit_id),
    CONSTRAINT uq_units_symbol UNIQUE (unit_symbol)
);

-- 6. AIR_READINGS
CREATE TABLE air_readings (
    reading_id     NUMBER       NOT NULL,
    station_id     NUMBER       NOT NULL,
    pollutant_id   NUMBER       NOT NULL,
    unit_id        NUMBER       NOT NULL,
    measured_at    DATE         NOT NULL,
    measured_val   NUMBER(10,2) NOT NULL,
    air_quality_ix NUMBER(6,2),
    status         VARCHAR2(20) DEFAULT 'PENDING_REVIEW' NOT NULL,
    created_at     DATE         DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_air_readings PRIMARY KEY (reading_id),
    CONSTRAINT fk_readings_station FOREIGN KEY (station_id) REFERENCES stations (station_id),
    CONSTRAINT fk_readings_pollutant FOREIGN KEY (pollutant_id) REFERENCES pollutants (pollutant_id),
    CONSTRAINT fk_readings_unit FOREIGN KEY (unit_id) REFERENCES units (unit_id),
    CONSTRAINT ck_readings_val CHECK (measured_val >= 0),
    CONSTRAINT ck_readings_aqi CHECK (air_quality_ix IS NULL OR (air_quality_ix >= 0 AND air_quality_ix <= 500)),
    CONSTRAINT ck_readings_status CHECK (status IN ('PENDING_REVIEW', 'APPROVED', 'REJECTED', 'ARCHIVED'))
);

-- 7. AIR_ALERTS
CREATE TABLE air_alerts (
    alert_id         NUMBER        NOT NULL,
    reading_id       NUMBER,
    station_id       NUMBER        NOT NULL,
    pollutant_id     NUMBER        NOT NULL,
    severity         VARCHAR2(20)  NOT NULL,
    alert_status     VARCHAR2(20)  DEFAULT 'OPEN' NOT NULL,
    alert_message    VARCHAR2(400) NOT NULL,
    resolution_note  VARCHAR2(400),
    triggered_at     DATE          DEFAULT SYSDATE NOT NULL,
    resolved_at      DATE,
    CONSTRAINT pk_air_alerts PRIMARY KEY (alert_id),
    CONSTRAINT fk_alerts_reading FOREIGN KEY (reading_id) REFERENCES air_readings (reading_id),
    CONSTRAINT fk_alerts_station FOREIGN KEY (station_id) REFERENCES stations (station_id),
    CONSTRAINT fk_alerts_pollutant FOREIGN KEY (pollutant_id) REFERENCES pollutants (pollutant_id),
    CONSTRAINT ck_alerts_severity CHECK (severity IN ('WARNING', 'CRITICAL')),
    CONSTRAINT ck_alerts_status CHECK (alert_status IN ('OPEN', 'RESOLVED')),
    CONSTRAINT ck_alerts_resolution CHECK (
        alert_status = 'OPEN'
        OR (alert_status = 'RESOLVED' AND resolution_note IS NOT NULL AND resolved_at IS NOT NULL)
    )
);

-- 8. AIR_PREDICTIONS
CREATE TABLE air_predictions (
    prediction_id    NUMBER       NOT NULL,
    zone_id          NUMBER       NOT NULL,
    pollutant_id     NUMBER       NOT NULL,
    target_date      DATE         NOT NULL,
    model_name       VARCHAR2(50) NOT NULL,
    predicted_val    NUMBER(10,2) NOT NULL,
    mae_score        NUMBER(10,2),
    risk_flag        VARCHAR2(15) DEFAULT 'NORMAL' NOT NULL,
    generated_at     DATE         DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_air_predictions PRIMARY KEY (prediction_id),
    CONSTRAINT fk_predictions_zone FOREIGN KEY (zone_id) REFERENCES zones (zone_id),
    CONSTRAINT fk_predictions_pollutant FOREIGN KEY (pollutant_id) REFERENCES pollutants (pollutant_id),
    CONSTRAINT ck_predictions_val CHECK (predicted_val >= 0),
    CONSTRAINT ck_predictions_risk CHECK (risk_flag IN ('NORMAL', 'ELEVATED', 'HIGH_RISK'))
);

-- 9. ROLES
CREATE TABLE roles (
    role_id    NUMBER        NOT NULL,
    role_code  VARCHAR2(30)  NOT NULL,
    role_name  VARCHAR2(80)  NOT NULL,
    CONSTRAINT pk_roles PRIMARY KEY (role_id),
    CONSTRAINT uq_roles_code UNIQUE (role_code),
    CONSTRAINT ck_roles_code CHECK (role_code IN ('CITIZEN', 'OFFICER', 'ADMIN'))
);

-- 10. ROLE_PERMISSIONS
CREATE TABLE role_permissions (
    permission_id  NUMBER       NOT NULL,
    role_id        NUMBER       NOT NULL,
    action_code    VARCHAR2(50) NOT NULL,
    is_allowed     CHAR(1)      DEFAULT 'Y' NOT NULL,
    CONSTRAINT pk_role_permissions PRIMARY KEY (permission_id),
    CONSTRAINT fk_perms_role FOREIGN KEY (role_id) REFERENCES roles (role_id),
    CONSTRAINT uq_role_action UNIQUE (role_id, action_code),
    CONSTRAINT ck_perms_allowed CHECK (is_allowed IN ('Y', 'N'))
);

-- 11. APP_USERS
CREATE TABLE app_users (
    user_id        NUMBER        NOT NULL,
    role_id        NUMBER        NOT NULL,
    username       VARCHAR2(60)  NOT NULL,
    full_name      VARCHAR2(120) NOT NULL,
    account_status VARCHAR2(20)  DEFAULT 'ACTIVE' NOT NULL,
    created_at     DATE          DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_app_users PRIMARY KEY (user_id),
    CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles (role_id),
    CONSTRAINT uq_users_username UNIQUE (username),
    CONSTRAINT ck_users_status CHECK (account_status IN ('ACTIVE', 'INACTIVE'))
);

-- 12. AUDIT_LOG
CREATE TABLE audit_log (
    audit_id     NUMBER        NOT NULL,
    user_id      NUMBER,
    changed_by   VARCHAR2(80)  NOT NULL,
    action_type  VARCHAR2(40)  NOT NULL,
    table_name   VARCHAR2(50)  NOT NULL,
    record_id    VARCHAR2(60),
    old_value    VARCHAR2(500),
    new_value    VARCHAR2(500),
    changed_at   DATE          DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_audit_log PRIMARY KEY (audit_id),
    CONSTRAINT fk_audit_user FOREIGN KEY (user_id) REFERENCES app_users (user_id),
    CONSTRAINT ck_audit_action CHECK (
        action_type IN ('INSERT', 'UPDATE', 'DELETE', 'APPROVE', 'RESOLVE', 'REJECT', 'LOAD')
    )
);





SELECT sequence_name
FROM user_sequences
ORDER BY sequence_name;





CREATE SEQUENCE seq_regions START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_zones START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_stations START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_pollutants START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_units START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_air_readings START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_air_alerts START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_air_predictions START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_roles START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_role_permissions START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_app_users START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_audit_log START WITH 1 INCREMENT BY 1;




SELECT table_name
FROM user_tables
WHERE table_name IN (
    'REGIONS', 'ZONES', 'STATIONS', 'POLLUTANTS', 'UNITS',
    'AIR_READINGS', 'AIR_ALERTS', 'AIR_PREDICTIONS',
    'ROLES', 'ROLE_PERMISSIONS', 'APP_USERS', 'AUDIT_LOG'
)
ORDER BY table_name;




SELECT table_name,
       COUNT(CASE WHEN constraint_type = 'P' THEN 1 END) AS pk,
       COUNT(CASE WHEN constraint_type = 'R' THEN 1 END) AS fk,
       COUNT(CASE WHEN constraint_type = 'C' THEN 1 END) AS ck
FROM   user_constraints
WHERE  table_name IN (
           'AIR_ALERTS', 'AIR_PREDICTIONS', 'AIR_READINGS', 'APP_USERS',
           'AUDIT_LOG', 'POLLUTANTS', 'REGIONS', 'ROLES',
           'ROLE_PERMISSIONS', 'STATIONS', 'UNITS', 'ZONES'
       )
GROUP BY table_name
ORDER BY table_name;