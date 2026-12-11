
CREATE TABLE sensor_types (
    sensor_type_id  NUMBER GENERATED ALWAYS AS IDENTITY,
    sensor_code     VARCHAR2(10)  NOT NULL,
    target_gases    VARCHAR2(100) NOT NULL,
    unit            VARCHAR2(20)  NOT NULL,
    min_valid       NUMBER        NOT NULL,
    max_valid       NUMBER        NOT NULL,
    CONSTRAINT pk_sensor_types PRIMARY KEY (sensor_type_id),
    CONSTRAINT uq_sensor_types_code UNIQUE (sensor_code),
    CONSTRAINT ck_sensor_types_range CHECK (min_valid < max_valid)
);

CREATE TABLE sensor_devices (
    device_id           NUMBER GENERATED ALWAYS AS IDENTITY,
    serial_no           VARCHAR2(30)  NOT NULL,
    site_id             NUMBER        NOT NULL,
    model               VARCHAR2(60)  DEFAULT 'ESP32-WROOM 8xMQ + DHT11' NOT NULL,
    status              VARCHAR2(10)  DEFAULT 'ACTIVE' NOT NULL,
    last_calibrated_at  DATE,
    calibrated_by       NUMBER,
    CONSTRAINT pk_sensor_devices PRIMARY KEY (device_id),
    CONSTRAINT fk_sensor_devices_sites FOREIGN KEY (site_id) REFERENCES sites (site_id),
    CONSTRAINT fk_sensor_devices_app_users FOREIGN KEY (calibrated_by) REFERENCES app_users (user_id),
    CONSTRAINT uq_sensor_devices_serial UNIQUE (serial_no),
    CONSTRAINT ck_sensor_devices_status CHECK (status IN ('ACTIVE', 'FAULTY', 'RETIRED'))
);

CREATE TABLE freshness_classes (
    class_id     NUMBER        NOT NULL,
    class_name   VARCHAR2(20)  NOT NULL,
    tvc_min      NUMBER(5,2)   NOT NULL,
    tvc_max      NUMBER(5,2)   NOT NULL,
    sale_policy  VARCHAR2(20)  NOT NULL,
    advice       VARCHAR2(200) NOT NULL,
    CONSTRAINT pk_freshness_classes PRIMARY KEY (class_id),
    CONSTRAINT uq_freshness_classes_name UNIQUE (class_name),
    CONSTRAINT ck_freshness_classes_id CHECK (class_id BETWEEN 1 AND 4),
    CONSTRAINT ck_freshness_classes_band CHECK (tvc_min < tvc_max),
    CONSTRAINT ck_freshness_classes_policy CHECK (sale_policy IN ('ALLOWED', 'NEEDS_APPROVAL', 'FORBIDDEN'))
);
