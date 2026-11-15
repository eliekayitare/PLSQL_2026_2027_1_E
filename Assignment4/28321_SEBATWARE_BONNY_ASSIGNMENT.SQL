--===============================================================================================
--    NAME:SEBATWARE BONNY ID: 28321 ASSIGNMENT 4
--===============================================================================================

-- ----------------------------------------------------------------------------------------------
-- 0.1 The log Table and sequence 
-- ----------------------------------------------------------------------------------------------

CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH 1;

CREATE TABLE REGISTRAR_LOG(
log_id NUMBER PRIMARY KEY,
action VARCHAR2(30) NOT NULL,
student_id NUMBER,
course_id NUMBER,
details VARCHAR2(400),
logged_by VARCHAR2(30) DEFAULT USER,
logged_at DATE DEFAULT SYSDATE,
CONSTRAINT chk_registrar_action CHECK (action IN('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))

);

