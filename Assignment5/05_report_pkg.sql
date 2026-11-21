-- ============================================================================
-- PACKAGE: report_pkg
-- Purpose: Read-only registrar reporting procedures (student transcript,
--          course roster, department summary, and tuition report)
-- Public : student_transcript, course_roster, department_summary,
--          tuition_report
-- Author : Izere Umwali Christa | ID: 28285
-- ============================================================================

-- ==================== 4.1. Specification ====================
CREATE OR REPLACE PACKAGE report_pkg AS

    PROCEDURE student_transcript(
        p_student_id IN students.student_id%TYPE
    );

    PROCEDURE course_roster(
        p_course_id IN courses.course_id%TYPE
    );

    PROCEDURE department_summary(
        p_department IN courses.department%TYPE DEFAULT NULL
    );

    PROCEDURE tuition_report(
        p_student_id IN students.student_id%TYPE DEFAULT NULL
    );

END report_pkg;
/

-- ==================== 4.2. Body & procedures ====================
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    PROCEDURE student_transcript(
        p_student_id IN students.student_id%TYPE
    ) IS
        v_stu_name   VARCHAR2(200);
        v_stu_gpa    students.gpa%TYPE;
        v_stu_status students.status%TYPE;
        v_row_cnt    PLS_INTEGER := 0;
        v_total_cred NUMBER := 0;
        v_score_sum  NUMBER := 0;
        v_graded_cnt PLS_INTEGER := 0;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(5);

        CURSOR c_enroll IS
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                c.semester,
                e.score,
                e.grade,
                e.status
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;
    BEGIN
        BEGIN
            SELECT gpa, status
            INTO v_stu_gpa, v_stu_status
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
                RETURN;
        END;

        v_stu_name := reg_util_pkg.student_name(p_student_id);

        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT : ' || v_stu_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('Status / Stored GPA: ' || NVL(v_stu_status, 'N/A') || ' / ' || NVL(TO_CHAR(v_stu_gpa, '0.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');

        FOR r IN c_enroll LOOP
            v_row_cnt := v_row_cnt + 1;
            v_rounded := reg_util_pkg.round_score(r.score);
            v_grade   := NVL(r.grade, reg_util_pkg.letter_grade(v_rounded));

            IF v_rounded IS NOT NULL THEN
                v_score_sum  := v_score_sum + v_rounded;
                v_graded_cnt := v_graded_cnt + 1;
            END IF;

            IF r.status = reg_constants_pkg.c_status_active THEN
                v_total_cred := v_total_cred + NVL(r.credits, 0);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 10) || ' | ' ||
                RPAD(SUBSTR(r.course_name, 1, 24), 24) || ' | ' ||
                'Cr: ' || NVL(TO_CHAR(r.credits), '0') || ' | ' ||
                'Score: ' || NVL(TO_CHAR(v_rounded, 'FM990.0'), 'N/A') || ' | ' ||
                'Grade: ' || NVL(v_grade, 'N/A') || ' | ' ||
                NVL(r.status, 'N/A')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
        IF v_row_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollment records found for this student.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_row_cnt || ' | Active Credits: ' || v_total_cred);
            IF v_graded_cnt > 0 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Calculated GPA: ' ||
                    TO_CHAR(
                        LEAST(
                            reg_constants_pkg.c_max_gpa,
                            ROUND((v_score_sum / v_graded_cnt) / reg_constants_pkg.c_gpa_divisor, 2)
                        ),
                        '0.00'
                    )
                );
            END IF;
        END IF;
        DBMS_OUTPUT.PUT_LINE('====================================================================');
    END student_transcript;

    PROCEDURE course_roster(
        p_course_id IN courses.course_id%TYPE
    ) IS
        v_code       courses.course_code%TYPE;
        v_name       courses.course_name%TYPE;
        v_instructor courses.instructor%TYPE;
        v_dept       courses.department%TYPE;
        v_max_stu    courses.max_students%TYPE;
        v_seats_rem  NUMBER;
        v_cnt        PLS_INTEGER := 0;

        CURSOR c_roster IS
            SELECT
                s.student_id,
                s.first_name,
                s.last_name,
                e.score,
                e.grade,
                e.status
            FROM enrollments e
            JOIN students s ON e.student_id = s.student_id
            WHERE e.course_id = p_course_id
            ORDER BY s.student_id;
    BEGIN
        BEGIN
            SELECT course_code, course_name, instructor, department, max_students
            INTO v_code, v_name, v_instructor, v_dept, v_max_stu
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Course ID ' || p_course_id || ' not found.');
                RETURN;
        END;

        v_seats_rem := reg_util_pkg.seats_left(p_course_id);

        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE ROSTER : ' || v_code || ' - ' || v_name || ' (ID: ' || p_course_id || ')');
        DBMS_OUTPUT.PUT_LINE('Dept/Instr    : ' || NVL(v_dept, 'N/A') || ' / ' || NVL(v_instructor, 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Seats Left    : ' || NVL(TO_CHAR(v_seats_rem), 'N/A') || ' / ' || NVL(TO_CHAR(v_max_stu), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');

        FOR r IN c_roster LOOP
            v_cnt := v_cnt + 1;
            DBMS_OUTPUT.PUT_LINE(
                RPAD(TO_CHAR(r.student_id), 8) || ' | ' ||
                RPAD(reg_util_pkg.student_name(r.first_name, r.last_name), 24) || ' | ' ||
                'Score: ' || NVL(TO_CHAR(reg_util_pkg.round_score(r.score), 'FM990.0'), 'N/A') || ' | ' ||
                'Grade: ' || NVL(r.grade, NVL(reg_util_pkg.letter_grade(reg_util_pkg.round_score(r.score)), 'N/A')) || ' | ' ||
                NVL(r.status, 'N/A')
            );
        END LOOP;

        IF v_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled in this course.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Total Enrolled Rows: ' || v_cnt);
        END IF;
        DBMS_OUTPUT.PUT_LINE('====================================================================');
    END course_roster;

    PROCEDURE department_summary(
        p_department IN courses.department%TYPE DEFAULT NULL
    ) IS
        v_dept_cnt  PLS_INTEGER := 0;
        v_seats_rem NUMBER;

        CURSOR c_dept IS
            SELECT
                c.course_id,
                c.course_code,
                c.course_name,
                c.department,
                c.max_students,
                COUNT(e.enrollment_id) AS enrolled_cnt,
                COUNT(e.score) AS graded_cnt,
                AVG(e.score) AS avg_score
            FROM courses c
            LEFT JOIN enrollments e ON c.course_id = e.course_id
            WHERE p_department IS NULL
               OR UPPER(TRIM(c.department)) = UPPER(TRIM(p_department))
            GROUP BY
                c.course_id,
                c.course_code,
                c.course_name,
                c.department,
                c.max_students
            ORDER BY c.department, c.course_code;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('DEPARTMENT SUMMARY : ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');

        FOR r IN c_dept LOOP
            v_dept_cnt  := v_dept_cnt + 1;
            v_seats_rem := reg_util_pkg.seats_left(r.course_id);

            DBMS_OUTPUT.PUT_LINE(
                RPAD(NVL(r.department, 'N/A'), 18) || ' | ' ||
                RPAD(r.course_code, 8) || ' | ' ||
                'Enr: ' || r.enrolled_cnt || ' | ' ||
                'Graded: ' || r.graded_cnt || ' | ' ||
                'Avg: ' || NVL(TO_CHAR(reg_util_pkg.round_score(r.avg_score), 'FM990.0'), 'N/A') || ' | ' ||
                'Seats Left: ' || NVL(TO_CHAR(v_seats_rem), 'N/A')
            );
        END LOOP;

        IF v_dept_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || NVL(p_department, 'N/A'));
        ELSE
            DBMS_OUTPUT.PUT_LINE('Total Courses Reported: ' || v_dept_cnt);
        END IF;
        DBMS_OUTPUT.PUT_LINE('====================================================================');
    END department_summary;

    PROCEDURE tuition_report(
        p_student_id IN students.student_id%TYPE DEFAULT NULL
    ) IS
        v_stu_cnt  PLS_INTEGER := 0;
        v_credits  NUMBER;
        v_tuition  NUMBER;

        CURSOR c_stu IS
            SELECT
                s.student_id,
                s.status,
                s.gpa
            FROM students s
            WHERE p_student_id IS NULL
               OR s.student_id = p_student_id
            ORDER BY s.student_id;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('TUITION REPORT : ' || CASE WHEN p_student_id IS NULL THEN 'ALL STUDENTS' ELSE 'STUDENT ID ' || p_student_id END);
        DBMS_OUTPUT.PUT_LINE('Rate per Credit: ' || reg_util_pkg.format_rwf(reg_constants_pkg.c_tuition_per_credit));
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');

        FOR r IN c_stu LOOP
            SELECT NVL(SUM(c.credits), 0)
            INTO v_credits
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = r.student_id
              AND e.status = reg_constants_pkg.c_status_active;

            v_tuition := v_credits * reg_constants_pkg.c_tuition_per_credit;
            v_stu_cnt := v_stu_cnt + 1;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(TO_CHAR(r.student_id), 8) || ' | ' ||
                RPAD(reg_util_pkg.student_name(r.student_id), 24) || ' | ' ||
                'Credits: ' || RPAD(TO_CHAR(v_credits), 3) || ' | ' ||
                'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
            );
        END LOOP;

        IF v_stu_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No matching student records found.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Total Students Reported: ' || v_stu_cnt);
        END IF;
        DBMS_OUTPUT.PUT_LINE('====================================================================');
    END tuition_report;

END report_pkg;
/

--A Quick test block to verify the procedures:
SET SERVEROUTPUT ON;
BEGIN
    report_pkg.student_transcript(1001);
    report_pkg.course_roster(101);
    report_pkg.department_summary('Computer Science');
    report_pkg.tuition_report(1001);
END;
/