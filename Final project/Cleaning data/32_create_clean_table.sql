CREATE TABLE CLEAN_HOSPITAL_OPD AS
SELECT *
FROM (
    SELECT
        S.*,
        ROW_NUMBER() OVER (
            PARTITION BY
                PATIENT_ID,
                UNNAMED_2,
                APPOINTMENT_ID,
                APPOINTMENT_START_DATETIME,
                PRESCRIPTION_DOCTOR_ID,
                PRESCRIPTION_DOCTOR_NAME,
                PRESCRIPTION_ORDER_ID,
                PRESCRIPTION_START_DATETIME,
                PRESCRIPTION_END_DATETIME,
                LAB_ID,
                LAB_NAME,
                LAB_START_DATETIME,
                LAB_END_DATETIME,
                IMAGING_REQUEST_ID,
                IMAGING_RESULT_ID,
                IMAGING_NAME,
                IMAGING_START_DATETIME,
                IMAGING_END_DATETIME,
                PHARMACY_SALE_LINE_ID,
                MEDICINE_NAME,
                PHARMACY_START_DATETIME,
                PHARMACY_END_DATETIME,
                FLOW_CODE,
                FLOW_NAME
            ORDER BY RECORD_NO
        ) AS DUPLICATE_RANK
    FROM STG_HOSPITAL_OPD S
)
WHERE DUPLICATE_RANK = 1;

SELECT COUNT(*) AS CLEAN_RECORDS
FROM CLEAN_HOSPITAL_OPD;