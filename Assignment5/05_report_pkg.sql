======================================================
--PACKAGE: report_pkg
--PURPOSE: Generate reports from the registrar system.
--Author: CYUSA Salim  ID: 29677
=======================================================
CREATE OR REPLACE PACKAGE report_pkg IS
    --------------------------------------------------
    -- Student Report
    --------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id NUMBER
    );
    --------------------------------------------------
    -- Course Report
    --------------------------------------------------
    PROCEDURE course_enrollment_report(
        p_course_id NUMBER
    );
    --------------------------------------------------
    -- GPA Report
    --------------------------------------------------
    PROCEDURE dean_list_report;
    --------------------------------------------------
    -- Registrar Summary
    --------------------------------------------------
    PROCEDURE system_summary;
END report_pkg;
/

--Package body
CREATE OR REPLACE PACKAGE BODY report_pkg IS
    --------------------------------------------------
    -- STUDENT TRANSCRIPT
    --------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id NUMBER
    )
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            '================================='
        );
        DBMS_OUTPUT.PUT_LINE(
            'STUDENT TRANSCRIPT'
        );
        DBMS_OUTPUT.PUT_LINE(
            '================================='
        );
        FOR rec IN
        (
            SELECT
                c.course_code,
                c.course_name,
                e.score
            FROM enrollments e
            JOIN courses c
              ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code,15)
                || RPAD(rec.course_name,30)
                || rec.score
            );
        END LOOP;
    END student_transcript;
    --------------------------------------------------
    -- COURSE ENROLLMENT REPORT
    --------------------------------------------------
    PROCEDURE course_enrollment_report(
        p_course_id NUMBER
    )
    IS
        v_total NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_total
        FROM enrollments
        WHERE course_id = p_course_id;
        DBMS_OUTPUT.PUT_LINE(
            'Course ID : ' || p_course_id
        );
        DBMS_OUTPUT.PUT_LINE(
            'Enrollments : ' || v_total
        );
    END course_enrollment_report;
    --------------------------------------------------
    -- DEAN LIST
    --------------------------------------------------
    PROCEDURE dean_list_report
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            '====== DEAN LIST ======'
        );
        FOR rec IN
        (
            SELECT
                student_id,
                first_name,
                last_name,
                gpa
            FROM students
            WHERE gpa >= 3.0
            ORDER BY gpa DESC
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.student_id || ' - '
                || rec.first_name || ' '
                || rec.last_name
                || ' GPA=' || rec.gpa
            );
        END LOOP;
    END dean_list_report;
    --------------------------------------------------
    -- SYSTEM SUMMARY
    --------------------------------------------------
    PROCEDURE system_summary
    IS
        v_students NUMBER;
        v_courses NUMBER;
        v_enrollments NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_students
        FROM students;
        SELECT COUNT(*)
        INTO v_courses
        FROM courses;
        SELECT COUNT(*)
        INTO v_enrollments
        FROM enrollments;
        DBMS_OUTPUT.PUT_LINE(
            '===== SYSTEM SUMMARY ====='
        );
        DBMS_OUTPUT.PUT_LINE(
            'Students    : ' || v_students
        );
        DBMS_OUTPUT.PUT_LINE(
            'Courses     : ' || v_courses
        );
        DBMS_OUTPUT.PUT_LINE(
            'Enrollments : ' || v_enrollments
        );
    END system_summary;
END report_pkg;
/

SET SERVER OUTPUT ON;
EXEC report_pkg.system_summary;