--====================================================================
-- SCRIPT : 01_setup_and_baseline.sql
-- PURPOSE :Phase 0 setup(REGISTRAR_LOG & sequence)
--          and SQL baseline queries (tution,CS
--          grades, and existing standlone objects)
-- AUTHOR : SEBATWARE Bonny  ID: 28321)
---====================================================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 140;

-- ============================================================================
-- PHASE 0.1: Conditional setup of REGISTRAR_LOG and REGISTRAR_LOG_SEQ
-- ============================================================================
DECLARE
    v_count NUMBER;
BEGIN
   
    SELECT COUNT(*)
      INTO v_count
      FROM user_tables
     WHERE table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id     NUMBER        CONSTRAINT pk_registrar_log PRIMARY KEY,
                action     VARCHAR2(30)  NOT NULL
                                         CONSTRAINT chk_reg_log_action CHECK (
                                             action IN (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE'')
                                         ),
                student_id NUMBER,
                course_id  NUMBER,
                details    VARCHAR2(400),
                logged_by  VARCHAR2(50)  DEFAULT USER,
                logged_at  DATE          DEFAULT SYSDATE
            )';
        DBMS_OUTPUT.PUT_LINE('Created table REGISTRAR_LOG.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG already exists - kept.');
    END IF;

    SELECT COUNT(*)
      INTO v_count
      FROM user_sequences
     WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE registrar_log_seq
                START WITH 1
                INCREMENT BY 1
                NOCACHE
                NOCYCLE';
        DBMS_OUTPUT.PUT_LINE('Created sequence REGISTRAR_LOG_SEQ.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ already exists - kept.');
    END IF;
END;
/



