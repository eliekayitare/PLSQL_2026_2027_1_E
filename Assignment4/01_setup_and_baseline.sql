
-- ============================================================
-- ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
--
-- PHASE 0: SETUP AND SQL BASELINE
--
-- Student 1: Djamaladine Salim | ID: 25962
-- ============================================================


-- ============================================================
-- TASK 0.1: CREATE REGISTRAR_LOG TABLE
-- ============================================================

CREATE TABLE REGISTRAR_LOG (
    LOG_ID NUMBER PRIMARY KEY,
    ACTION VARCHAR2(30) NOT NULL,
    STUDENT_ID NUMBER,
    COURSE_ID NUMBER,
    DETAILS VARCHAR2(400),
    LOGGED_BY VARCHAR2(30) DEFAULT USER,
    LOGGED_AT DATE DEFAULT SYSDATE,

    CONSTRAINT CHK_REGISTRAR_ACTION
    CHECK (
        ACTION IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);


CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;


DESC REGISTRAR_LOG;

SELECT SEQUENCE_NAME, LAST_NUMBER
FROM USER_SEQUENCES
WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';


-- ============================================================
-- TASK 0.2: SQL BASELINE
-- ============================================================
-- ------------------------------------------------------------
-- QUERY 1: CAPACITY OVERVIEW
-- ------------------------------------------------------------

SELECT
    C.COURSE_CODE,
    C.COURSE_NAME,
    C.MAX_STUDENTS,
    COUNT(E.ENROLLMENT_ID) AS ACTIVE_ENROLLMENTS,

    C.MAX_STUDENTS - COUNT(E.ENROLLMENT_ID) AS SEATS_LEFT,

    ROUND(
        COUNT(E.ENROLLMENT_ID) * 100 /
        NULLIF(C.MAX_STUDENTS, 0),
        1
    ) AS FILL_RATE_PERCENT

FROM COURSES C

LEFT JOIN ENROLLMENTS E
    ON C.COURSE_ID = E.COURSE_ID
    AND E.STATUS = 'Active'

GROUP BY
    C.COURSE_ID,
    C.COURSE_CODE,
    C.COURSE_NAME,
    C.MAX_STUDENTS

ORDER BY FILL_RATE_PERCENT DESC NULLS LAST;


-- ------------------------------------------------------------
-- QUERY 2: GPA CHECK
-- ------------------------------------------------------------

SELECT
    S.STUDENT_ID,
    S.FIRST_NAME,
    S.LAST_NAME,
    S.GPA AS STORED_GPA,

    ROUND(
        LEAST(AVG(E.SCORE) / 25, 4.00),
        2
    ) AS CALCULATED_GPA,

    ROUND(
        ABS(
            S.GPA -
            LEAST(AVG(E.SCORE) / 25, 4.00)
        ),
        2
    ) AS GPA_DIFFERENCE

FROM STUDENTS S

JOIN ENROLLMENTS E
    ON S.STUDENT_ID = E.STUDENT_ID

WHERE E.SCORE IS NOT NULL

GROUP BY
    S.STUDENT_ID,
    S.FIRST_NAME,
    S.LAST_NAME,
    S.GPA

HAVING ABS(
    S.GPA - LEAST(AVG(E.SCORE) / 25, 4.00)
) > 0.5

ORDER BY GPA_DIFFERENCE DESC;


-- ------------------------------------------------------------
-- QUERY 3: STUDENTS WAITING FOR GRADES
-- ------------------------------------------------------------

SELECT
    S.STUDENT_ID,
    S.FIRST_NAME,
    S.LAST_NAME,

    (
        SELECT COUNT(*)
        FROM ENROLLMENTS E
        WHERE E.STUDENT_ID = S.STUDENT_ID
          AND E.SCORE IS NULL
    ) AS UNGRADED_COURSES

FROM STUDENTS S

WHERE EXISTS (
    SELECT 1
    FROM ENROLLMENTS E
    WHERE E.STUDENT_ID = S.STUDENT_ID
      AND E.SCORE IS NULL
)

ORDER BY S.STUDENT_ID;


-- ============================================================
-- END OF PHASE 0
-- ============================================================
