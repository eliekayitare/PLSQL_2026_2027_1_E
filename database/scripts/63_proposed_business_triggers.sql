
-- ============================================================
-- CommodityIQ - Additional Business Automation Triggers
-- File: 63_proposed_business_triggers.sql
-- Author: MANZI KEVIN
--
-- Purpose:
-- Four automatic business actions beyond audit logging.
--
-- Trigger 1: Automatically deactivate previous alert configs.
-- Trigger 2: Automatically stamp completed data loads.
-- Trigger 3: Automatically record rejected staging rows.
-- Trigger 4: Automatically complete model runs after forecasts.
--
-- IMPORTANT:
-- This script is proposed for review.
-- Do not execute until approved.
--
-- Existing tables, packages and audit triggers are preserved.
-- ============================================================

SET DEFINE OFF;


-- ============================================================
-- SUPPORTING TABLE: PRICE_ALERT_CONFIG_MUTEX
--
-- A single database row serializes all changes to alert
-- configurations. The row lock is held until the caller commits
-- or rolls back. This prevents two concurrent sessions from
-- independently leaving two active configurations for a source.
--
-- The trigger below takes this lock for INSERT and UPDATE DML.
-- This table contains no user data or credentials.
-- ============================================================

DECLARE
    e_object_exists EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_object_exists, -955);
BEGIN
    EXECUTE IMMEDIATE '
        CREATE TABLE PRICE_ALERT_CONFIG_MUTEX (
            MUTEX_ID NUMBER(1) NOT NULL,
            CONSTRAINT PK_PRICE_ALERT_CONFIG_MUTEX PRIMARY KEY (MUTEX_ID),
            CONSTRAINT CK_PRICE_ALERT_CONFIG_MUTEX CHECK (MUTEX_ID = 1)
        )
    ';
EXCEPTION
    WHEN e_object_exists THEN
        NULL;
END;
/

MERGE INTO PRICE_ALERT_CONFIG_MUTEX target
USING (SELECT 1 AS MUTEX_ID FROM DUAL) source
   ON (target.MUTEX_ID = source.MUTEX_ID)
WHEN NOT MATCHED THEN
    INSERT (MUTEX_ID) VALUES (source.MUTEX_ID);

-- Persist the singleton mutex row so later application sessions can lock it.
COMMIT;


-- ============================================================
-- TRIGGER 1:
-- TRG_DEACTIVATE_OLD_ALERT_CONFIGS
--
-- Event:
-- INSERT or UPDATE of IS_ACTIVE / ALERT_SOURCE.
--
-- Automatic action:
-- When a new active configuration is created, previous active
-- configurations for the same source are deactivated.
--
-- Rules:
-- 1. Inactive historical configurations do not deactivate
--    existing active configurations.
-- 2. Only one new active configuration per source is allowed
--    in one SQL statement.
-- 3. Different sources can be processed together.
-- 4. A supporting mutex row serializes concurrent INSERT/UPDATE
--    statements, including direct SQL changes and package calls.
-- 5. AFTER STATEMENT avoids mutating-table errors when previous
--    configurations are deactivated.
-- 6. The mutex lock is released by the caller's COMMIT/ROLLBACK.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_DEACTIVATE_OLD_ALERT_CONFIGS
FOR INSERT OR UPDATE OF IS_ACTIVE, ALERT_SOURCE
ON PRICE_ALERT_CONFIGS
COMPOUND TRIGGER

    TYPE t_source_tab IS TABLE OF
        PRICE_ALERT_CONFIGS.ALERT_SOURCE%TYPE
        INDEX BY PLS_INTEGER;

    TYPE t_id_tab IS TABLE OF
        PRICE_ALERT_CONFIGS.ALERT_CONFIG_ID%TYPE
        INDEX BY PLS_INTEGER;

    v_sources t_source_tab;
    v_ids     t_id_tab;
    v_count   PLS_INTEGER := 0;


    -- --------------------------------------------------------
    -- BEFORE STATEMENT
    -- Serialize configuration changes across database sessions.
    -- The lock remains held until the calling transaction ends.
    -- --------------------------------------------------------

    BEFORE STATEMENT IS
        v_mutex_id NUMBER;
    BEGIN
        SELECT MUTEX_ID
          INTO v_mutex_id
          FROM PRICE_ALERT_CONFIG_MUTEX
         WHERE MUTEX_ID = 1
         FOR UPDATE;
    END BEFORE STATEMENT;


    -- --------------------------------------------------------
    -- AFTER EACH ROW
    -- Collect only configurations that are ACTIVE.
    -- --------------------------------------------------------

    AFTER EACH ROW IS
    BEGIN

        IF :NEW.IS_ACTIVE = 'Y' THEN

            IF :NEW.ALERT_SOURCE IS NULL THEN

                RAISE_APPLICATION_ERROR(
                    -20041,
                    'An active alert configuration must have an alert source.'
                );

            END IF;


            -- Detect duplicate active sources in this statement.
            FOR i IN 1 .. v_count LOOP

                IF v_sources(i) = :NEW.ALERT_SOURCE THEN

                    RAISE_APPLICATION_ERROR(
                        -20042,
                        'Only one active alert configuration per source '
                        || 'can be created or activated in one statement. '
                        || 'Source: ' || :NEW.ALERT_SOURCE
                    );

                END IF;

            END LOOP;


            -- Store the new active configuration.
            v_count := v_count + 1;

            v_sources(v_count) := :NEW.ALERT_SOURCE;
            v_ids(v_count)     := :NEW.ALERT_CONFIG_ID;

        END IF;

    END AFTER EACH ROW;


    -- --------------------------------------------------------
    -- AFTER STATEMENT
    -- Deactivate previous active configurations.
    --
    -- This section runs after the original INSERT or UPDATE.
    -- It is safe to query and update PRICE_ALERT_CONFIGS here.
    -- --------------------------------------------------------

    AFTER STATEMENT IS
    BEGIN

        FOR i IN 1 .. v_count LOOP

            UPDATE PRICE_ALERT_CONFIGS

            SET
                IS_ACTIVE = 'N',

                EFFECTIVE_TO =
                    GREATEST(
                        TRUNC(SYSDATE),
                        EFFECTIVE_FROM
                    ),

                UPDATED_AT = SYSDATE

            WHERE ALERT_SOURCE = v_sources(i)

              AND IS_ACTIVE = 'Y'

              AND ALERT_CONFIG_ID <> v_ids(i);

        END LOOP;

    END AFTER STATEMENT;

END TRG_DEACTIVATE_OLD_ALERT_CONFIGS;
/


-- ============================================================
-- TRIGGER 2:
-- TRG_AUTO_COMPLETE_LOAD_RUN
--
-- Event:
-- DATA_LOAD_RUNS.STATUS changes from STARTED to COMPLETED.
--
-- Automatic action:
-- Ensures load_completed_at is populated.
--
-- Important:
-- Script 53 remains responsible for actual load completion.
-- It validates accepted/rejected totals before setting
-- STATUS = COMPLETED.
--
-- This trigger is a timestamp safety mechanism.
-- It must never complete a load prematurely.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUTO_COMPLETE_LOAD_RUN

BEFORE UPDATE OF STATUS
ON DATA_LOAD_RUNS

FOR EACH ROW

WHEN (
    OLD.STATUS = 'STARTED'
    AND NEW.STATUS = 'COMPLETED'
)

BEGIN

    IF :NEW.load_completed_at IS NULL THEN

        :NEW.load_completed_at := SYSTIMESTAMP;

    END IF;

END;
/


-- ============================================================
-- TRIGGER 3:
-- TRG_AUTO_POPULATE_DATA_REJECTS
--
-- Event:
-- A staging row changes to REJECTED from a non-REJECTED state.
--
-- Automatic action:
-- Inserts the rejected staging row into DATA_REJECTS.
--
-- Duplicate protection:
-- UQ_DATA_REJECTS_STAGE guarantees one reject record per
-- STAGE_ID.
--
-- NULL-SAFE condition:
-- Handles a previous VALIDATION_STATUS that was NULL.
--
-- Compatible with DATA_QUALITY_PKG.PR_POPULATE_REJECTS:
-- The package handles batch back-filling, while this trigger
-- handles real-time rejection events.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUTO_POPULATE_DATA_REJECTS

AFTER UPDATE OF VALIDATION_STATUS
ON STG_PRICE_OBSERVATIONS

FOR EACH ROW

WHEN (
    NEW.VALIDATION_STATUS = 'REJECTED'
    AND (
        OLD.VALIDATION_STATUS IS NULL
        OR OLD.VALIDATION_STATUS <> 'REJECTED'
    )
)

BEGIN

    INSERT INTO DATA_REJECTS (
        STAGE_ID,
        REJECTION_REASON,
        REJECTED_AT
    )

    VALUES (
        :NEW.STAGE_ID,

        NVL(
            TRIM(:NEW.VALIDATION_MESSAGE),
            'Rejected during validation; no message recorded.'
        ),

        SYSTIMESTAMP
    );

EXCEPTION

    WHEN DUP_VAL_ON_INDEX THEN

        -- A reject record already exists for this STAGE_ID.
        NULL;

END;
/


-- ============================================================
-- TRIGGER 4:
-- TRG_AUTO_COMPLETE_MODEL_RUN
--
-- Event:
-- INSERT into PRICE_PREDICTIONS.
--
-- Automatic action:
-- Marks MODEL_RUNS.STATUS = COMPLETED only after the complete
-- expected forecast horizon has been stored.
--
-- Example:
-- FORECAST_HORIZON_MONTHS = 6
--
-- Predictions 1-5:
-- MODEL_RUNS.STATUS remains RUNNING.
--
-- Prediction 6:
-- MODEL_RUNS.STATUS becomes COMPLETED.
--
-- Uses AFTER STATEMENT to avoid querying the triggering
-- PRICE_PREDICTIONS table from a row-level trigger.
--
-- Existing model runs already marked COMPLETED remain
-- unchanged.
--
-- FUTURE LOADER REQUIREMENT:
-- backend/load_forecasts_to_oracle.py must create new model
-- runs with STATUS = 'RUNNING' before inserting predictions.
--
-- Do not reload existing model runs or prediction records
-- merely to test this trigger.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUTO_COMPLETE_MODEL_RUN

FOR INSERT ON PRICE_PREDICTIONS

COMPOUND TRIGGER

    TYPE t_run_id_tab IS TABLE OF
        PRICE_PREDICTIONS.MODEL_RUN_ID%TYPE
        INDEX BY PLS_INTEGER;

    v_run_ids   t_run_id_tab;
    v_run_count PLS_INTEGER := 0;


    -- --------------------------------------------------------
    -- Check whether a model run was already collected.
    -- --------------------------------------------------------

    FUNCTION already_collected(
        p_id IN PRICE_PREDICTIONS.MODEL_RUN_ID%TYPE
    )
    RETURN BOOLEAN
    IS
    BEGIN

        FOR i IN 1 .. v_run_count LOOP

            IF v_run_ids(i) = p_id THEN

                RETURN TRUE;

            END IF;

        END LOOP;

        RETURN FALSE;

    END already_collected;


    -- --------------------------------------------------------
    -- AFTER EACH ROW
    -- Collect each affected MODEL_RUN_ID once.
    -- --------------------------------------------------------

    AFTER EACH ROW IS
    BEGIN

        IF NOT already_collected(:NEW.MODEL_RUN_ID) THEN

            v_run_count := v_run_count + 1;

            v_run_ids(v_run_count) := :NEW.MODEL_RUN_ID;

        END IF;

    END AFTER EACH ROW;


    -- --------------------------------------------------------
    -- AFTER STATEMENT
    -- Compare actual prediction count with expected horizon.
    -- --------------------------------------------------------

    AFTER STATEMENT IS

        v_actual   NUMBER;
        v_expected NUMBER;

    BEGIN

        FOR i IN 1 .. v_run_count LOOP

            SELECT
                COUNT(PP.PREDICTION_ID),
                MR.FORECAST_HORIZON_MONTHS

            INTO
                v_actual,
                v_expected

            FROM PRICE_PREDICTIONS PP

            JOIN MODEL_RUNS MR
              ON MR.MODEL_RUN_ID = PP.MODEL_RUN_ID

            WHERE PP.MODEL_RUN_ID = v_run_ids(i)

            GROUP BY MR.FORECAST_HORIZON_MONTHS;


            -- Complete only when the entire forecast horizon
            -- exists and the run is still PLANNED or RUNNING.

            IF v_actual = v_expected THEN

                UPDATE MODEL_RUNS

                SET STATUS = 'COMPLETED'

                WHERE MODEL_RUN_ID = v_run_ids(i)

                  AND STATUS IN ('RUNNING', 'PLANNED');

            END IF;

        END LOOP;

    END AFTER STATEMENT;

END TRG_AUTO_COMPLETE_MODEL_RUN;
/


-- ============================================================
-- COMPILATION VERIFICATION
-- ============================================================

SHOW ERRORS TRIGGER TRG_DEACTIVATE_OLD_ALERT_CONFIGS;

SHOW ERRORS TRIGGER TRG_AUTO_COMPLETE_LOAD_RUN;

SHOW ERRORS TRIGGER TRG_AUTO_POPULATE_DATA_REJECTS;

SHOW ERRORS TRIGGER TRG_AUTO_COMPLETE_MODEL_RUN;


-- ============================================================
-- VERIFY SUPPORTING MUTEX ROW
-- ============================================================

SELECT MUTEX_ID
FROM PRICE_ALERT_CONFIG_MUTEX;


-- ============================================================
-- VERIFY TRIGGER INVENTORY
-- ============================================================

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    TRIGGER_TYPE,
    STATUS

FROM USER_TRIGGERS

WHERE TRIGGER_NAME IN (
    'TRG_DEACTIVATE_OLD_ALERT_CONFIGS',
    'TRG_AUTO_COMPLETE_LOAD_RUN',
    'TRG_AUTO_POPULATE_DATA_REJECTS',
    'TRG_AUTO_COMPLETE_MODEL_RUN'
)

ORDER BY TRIGGER_NAME;


-- ============================================================
-- VERIFY COMPILATION ERRORS
-- ============================================================

SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT

FROM USER_ERRORS

WHERE NAME IN (
    'TRG_DEACTIVATE_OLD_ALERT_CONFIGS',
    'TRG_AUTO_COMPLETE_LOAD_RUN',
    'TRG_AUTO_POPULATE_DATA_REJECTS',
    'TRG_AUTO_COMPLETE_MODEL_RUN'
)

ORDER BY NAME, SEQUENCE;


-- ============================================================
-- END OF SCRIPT 63
-- ============================================================
