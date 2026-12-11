CREATE TABLE roles (
    role_id NUMBER GENERATED ALWAYS AS IDENTITY,
    role_name VARCHAR2(50) NOT NULL,
    description VARCHAR2(255),

    CONSTRAINT pk_roles PRIMARY KEY (role_id),
    CONSTRAINT uq_role_name UNIQUE (role_name)
);

CREATE TABLE regions (
    region_id NUMBER GENERATED ALWAYS AS IDENTITY,
    region_name VARCHAR2(100) NOT NULL,

    CONSTRAINT pk_regions PRIMARY KEY (region_id),
    CONSTRAINT uq_region_name UNIQUE (region_name)
);


CREATE TABLE tourism_indicators (
    indicator_id NUMBER GENERATED ALWAYS AS IDENTITY,
    indicator_code VARCHAR2(30) NOT NULL,
    indicator_name VARCHAR2(255) NOT NULL,
    unit_of_measure VARCHAR2(50) NOT NULL,
    description VARCHAR2(500),

    CONSTRAINT pk_indicators PRIMARY KEY (indicator_id),
    CONSTRAINT uq_indicator_code UNIQUE (indicator_code)
);

CREATE TABLE data_sources (
    source_id NUMBER GENERATED ALWAYS AS IDENTITY,
    source_name VARCHAR2(150) NOT NULL,
    source_url VARCHAR2(500),
    license_type VARCHAR2(100),
    date_added DATE DEFAULT SYSDATE NOT NULL,

    CONSTRAINT pk_sources PRIMARY KEY (source_id)
);

CREATE TABLE staging_tourism_data (
    country_name VARCHAR2(150),
    country_code VARCHAR2(3),
    indicator_name VARCHAR2(255),
    indicator_code VARCHAR2(30),
    report_year NUMBER(4),
    observation_value NUMBER,
    region VARCHAR2(100),
    income_group VARCHAR2(100)
);



SELECT table_name
FROM user_tables
ORDER BY table_name;


CREATE TABLE users (
    user_id NUMBER GENERATED ALWAYS AS IDENTITY,
    full_name VARCHAR2(100) NOT NULL,
    username VARCHAR2(50) NOT NULL,
    email VARCHAR2(150) NOT NULL,
    password_hash VARCHAR2(255) NOT NULL,
    role_id NUMBER NOT NULL,
    status VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
    created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT pk_users PRIMARY KEY (user_id),
    CONSTRAINT uq_username UNIQUE (username),
    CONSTRAINT uq_user_email UNIQUE (email),
    CONSTRAINT fk_user_role FOREIGN KEY (role_id)
        REFERENCES roles(role_id),
    CONSTRAINT chk_user_status
        CHECK (status IN ('ACTIVE', 'INACTIVE'))
);

CREATE TABLE countries (
    country_id NUMBER GENERATED ALWAYS AS IDENTITY,
    country_code VARCHAR2(3) NOT NULL,
    country_name VARCHAR2(150) NOT NULL,
    region_id NUMBER NOT NULL,
    income_group VARCHAR2(100),

    CONSTRAINT pk_countries PRIMARY KEY (country_id),
    CONSTRAINT uq_country_code UNIQUE (country_code),
    CONSTRAINT fk_country_region FOREIGN KEY (region_id)
        REFERENCES regions(region_id)
);

CREATE TABLE tourism_observations (
    observation_id NUMBER GENERATED ALWAYS AS IDENTITY,
    country_id NUMBER NOT NULL,
    indicator_id NUMBER NOT NULL,
    source_id NUMBER NOT NULL,
    report_year NUMBER(4) NOT NULL,
    observation_value NUMBER NOT NULL,
    created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    updated_at TIMESTAMP,

    CONSTRAINT pk_observations
        PRIMARY KEY (observation_id),

    CONSTRAINT fk_obs_country
        FOREIGN KEY (country_id)
        REFERENCES countries(country_id),

    CONSTRAINT fk_obs_indicator
        FOREIGN KEY (indicator_id)
        REFERENCES tourism_indicators(indicator_id),

    CONSTRAINT fk_obs_source
        FOREIGN KEY (source_id)
        REFERENCES data_sources(source_id),

    CONSTRAINT uq_observation
        UNIQUE (country_id, indicator_id, report_year),

    CONSTRAINT chk_obs_value
        CHECK (observation_value >= 0),

    CONSTRAINT chk_report_year
        CHECK (report_year BETWEEN 1900 AND 2100)
);

CREATE TABLE system_logs (
    log_id NUMBER GENERATED ALWAYS AS IDENTITY,
    user_id NUMBER,
    action_type VARCHAR2(50) NOT NULL,
    action_description VARCHAR2(1000),
    log_status VARCHAR2(10) DEFAULT 'SUCCESS' NOT NULL,
    log_date TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT pk_system_logs PRIMARY KEY (log_id),

    CONSTRAINT fk_log_user FOREIGN KEY (user_id)
        REFERENCES users(user_id),

    CONSTRAINT chk_log_status
        CHECK (log_status IN ('SUCCESS', 'FAILED'))
);

SELECT table_name
FROM user_tables
ORDER BY table_name;

CREATE TABLE tourism_history (
    history_id NUMBER GENERATED ALWAYS AS IDENTITY,
    observation_id NUMBER NOT NULL,
    country_id NUMBER NOT NULL,
    indicator_id NUMBER NOT NULL,
    report_year NUMBER(4) NOT NULL,
    old_value NUMBER,
    new_value NUMBER,
    action_type VARCHAR2(10) NOT NULL,
    changed_by VARCHAR2(128) NOT NULL,
    changed_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT pk_tourism_history
        PRIMARY KEY (history_id),

    CONSTRAINT fk_hist_country
        FOREIGN KEY (country_id)
        REFERENCES countries(country_id),

    CONSTRAINT fk_hist_indicator
        FOREIGN KEY (indicator_id)
        REFERENCES tourism_indicators(indicator_id),

    CONSTRAINT chk_history_action
        CHECK (action_type IN ('INSERT', 'UPDATE', 'DELETE'))
);

CREATE TABLE tourism_alerts (
    alert_id NUMBER GENERATED ALWAYS AS IDENTITY,
    country_id NUMBER NOT NULL,
    indicator_id NUMBER NOT NULL,
    report_year NUMBER(4) NOT NULL,
    alert_type VARCHAR2(30) NOT NULL,
    alert_message VARCHAR2(500) NOT NULL,
    growth_rate NUMBER(12,2),
    severity VARCHAR2(10) NOT NULL,
    status VARCHAR2(15) DEFAULT 'PENDING' NOT NULL,
    created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT pk_tourism_alerts
        PRIMARY KEY (alert_id),

    CONSTRAINT fk_alert_country
        FOREIGN KEY (country_id)
        REFERENCES countries(country_id),

    CONSTRAINT fk_alert_indicator
        FOREIGN KEY (indicator_id)
        REFERENCES tourism_indicators(indicator_id),

    CONSTRAINT chk_alert_severity
        CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH')),

    CONSTRAINT chk_alert_status
        CHECK (status IN ('PENDING', 'REVIEWED', 'RESOLVED')),

    CONSTRAINT chk_alert_type
        CHECK (alert_type IN ('DECLINE', 'GROWTH'))
);

CREATE TABLE prediction_results (
    prediction_id NUMBER GENERATED ALWAYS AS IDENTITY,
    country_id NUMBER NOT NULL,
    indicator_id NUMBER NOT NULL,
    prediction_year NUMBER(4) NOT NULL,
    predicted_value NUMBER NOT NULL,
    prediction_method VARCHAR2(30) NOT NULL,
    training_end_year NUMBER(4) NOT NULL,
    created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT pk_predictions
        PRIMARY KEY (prediction_id),

    CONSTRAINT fk_pred_country
        FOREIGN KEY (country_id)
        REFERENCES countries(country_id),

    CONSTRAINT fk_pred_indicator
        FOREIGN KEY (indicator_id)
        REFERENCES tourism_indicators(indicator_id),

    CONSTRAINT chk_pred_value
        CHECK (predicted_value >= 0),

    CONSTRAINT chk_pred_method
        CHECK (prediction_method IN (
            'MOVING_AVERAGE',
            'LINEAR_REGRESSION'
        )),

    CONSTRAINT chk_pred_year
        CHECK (prediction_year > training_end_year)
);


SELECT table_name
FROM user_tables
ORDER BY table_name;

SELECT COUNT(*) AS total_tables
FROM user_tables;