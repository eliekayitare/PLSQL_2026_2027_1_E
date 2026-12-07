-- Hehe n'ubusinzi Rwanda - Step 5C
-- Run as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW before running this script.');
    END IF;
END;
/

CREATE TABLE provinces (
    province_id NUMBER PRIMARY KEY,
    province_name VARCHAR2(50) NOT NULL UNIQUE
);

CREATE TABLE districts (
    district_id NUMBER PRIMARY KEY,
    district_name VARCHAR2(50) NOT NULL UNIQUE,
    province_id NUMBER NOT NULL,
    CONSTRAINT fk_district_province
        FOREIGN KEY (province_id) REFERENCES provinces(province_id)
);

SELECT table_name
FROM user_tables
ORDER BY table_name;
