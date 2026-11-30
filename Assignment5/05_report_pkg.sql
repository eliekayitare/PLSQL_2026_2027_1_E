-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Tuition calculation, student transcript,
--           and course grade/seat reports (R6, R10)
-- Public  : tuition_for_student,
--           tuition_for_credits,
--           student_transcript, course_report
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/


