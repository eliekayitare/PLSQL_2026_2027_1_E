-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Tuition and academic reports
-- Public  : tuition_for_student,
--           tuition_for_credits,
--           student_transcript,
--           course_report
-- Author  : [UMUTONIWASE Sonia] | ID: [20251IMA013]

-- ===========================================

 phase4,report_pkg
CODE:

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculate tuition for one student
    FUNCTION tuition_for_student (
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    -- Calculate tuition using total credits
    FUNCTION tuition_for_credits (
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Print one student's academic transcript
    PROCEDURE student_transcript (
        p_student_id IN NUMBER
    );

    -- Print course reports by department
    PROCEDURE course_report (
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/ 

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REPORT_PKG'; 



CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- =========================================
    -- FUNCTION: tuition_for_credits
    -- Purpose: Calculate tuition from credits.
    -- Rule: R10
    -- =========================================

    FUNCTION tuition_for_credits (
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- =========================================
    -- FUNCTION: tuition_for_student
    -- Purpose: Calculate a student's tuition.
    -- Rule: R10
    -- =========================================

    FUNCTION tuition_for_student (
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(C.CREDITS), 0)
        INTO v_total_credits
        FROM ENROLLMENTS E
        JOIN COURSES C
          ON E.COURSE_ID = C.COURSE_ID
        WHERE E.STUDENT_ID = p_student_id
          AND E.STATUS = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- =========================================
    -- PROCEDURE: student_transcript
    -- Purpose: Display a student's academic record.
    -- =========================================

    PROCEDURE student_transcript (
        p_student_id IN NUMBER
    )
    IS
        v_gpa STUDENTS.GPA%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('       STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('================================');

        FOR r IN (
            SELECT C.COURSE_CODE,
                   C.COURSE_NAME,
                   C.CREDITS,
                   E.SCORE,
                   E.GRADE
            FROM ENROLLMENTS E
            JOIN COURSES C
              ON E.COURSE_ID = C.COURSE_ID
            WHERE E.STUDENT_ID = p_student_id
              AND E.STATUS = reg_constants_pkg.c_enrollment_active
            ORDER BY C.COURSE_CODE
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.COURSE_CODE || ' - ' ||
                r.COURSE_NAME ||
                ' | Credits: ' || r.CREDITS ||
                ' | Score: ' || NVL(TO_CHAR(r.SCORE), 'Not graded') ||
                ' | Grade: ' || NVL(r.GRADE, 'Not graded')
            );

            v_total_credits := v_total_credits + r.CREDITS;
        END LOOP;

        SELECT GPA
        INTO v_gpa
        FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available'));
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE('================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student not found.');
    END student_transcript;


    -- =========================================
    -- PROCEDURE: course_report
    -- Purpose: Display course enrollment reports.
    -- Full implementation will be added next.
    -- =========================================

   
    -- =========================================
    -- PROCEDURE: course_report
    -- Purpose: Display course enrollment reports.
    -- =========================================

    PROCEDURE course_report (
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        CURSOR c_courses IS
            SELECT COURSE_ID,
                   COURSE_CODE,
                   COURSE_NAME,
                   DEPARTMENT
            FROM COURSES
            WHERE p_department IS NULL
               OR UPPER(DEPARTMENT) = UPPER(p_department)
            ORDER BY COURSE_CODE;

        CURSOR c_enrollments (
            p_course_id IN NUMBER
        ) IS
            SELECT SCORE
            FROM ENROLLMENTS
            WHERE COURSE_ID = p_course_id;

        v_course c_courses%ROWTYPE;
        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;
        v_grade VARCHAR2(1);

    BEGIN
        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            FOR e IN c_enrollments(v_course.COURSE_ID)
            LOOP
                IF e.SCORE IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(e.SCORE);

                    CASE v_grade
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        WHEN 'F' THEN v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('--------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                v_course.COURSE_CODE || ' - ' ||
                v_course.COURSE_NAME
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_course.DEPARTMENT
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' ||
                reg_util_pkg.seats_left(v_course.COURSE_ID)
            );

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_a ||
                ' | B: ' || v_b ||
                ' | C: ' || v_c ||
                ' | D: ' || v_d ||
                ' | F: ' || v_f ||
                ' | Ungraded: ' || v_ungraded
            );

        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('--------------------------------');

    END course_report;
    
    END report_pkg;
    /
    
    SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REPORT_PKG'
ORDER BY OBJECT_TYPE;

--This procedure is used to generate reports about courses in the university. It displays course information, department, available seats and the number of students who received each grade.
--
--It uses an outer cursor to retrieve courses and an inner parameterized cursor to retrieve students' scores for each course. The procedure checks each score using the letter_grade function and counts the number of A, B, C, D and F grades. It also counts students who have not received scores.
--
--Finally, it displays the course report using DBMS_OUTPUT.PUT_LINE and closes the cursor after processing all courses.

--Test 1: Testing Tuition Calculation for Students

SELECT
    STUDENT_ID,
    FIRST_NAME || ' ' || LAST_NAME AS FULL_NAME,
    report_pkg.tuition_for_student(STUDENT_ID) AS TUITION
FROM STUDENTS
WHERE STUDENT_ID BETWEEN 1001 AND 1010
ORDER BY STUDENT_ID;

--This test checks the tuition amount for students from 1001 to 1010. It calls the tuition_for_student function for each student and displays their ID, full name and calculated tuition.

--Test 2: Testing Student Transcript
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.student_transcript(1001);
END;
/
--This test calls the student_transcript procedure for student ID 1001. It displays the student's course codes, course names, credits, scores, grades, GPA, total credits and tuition.
--Test 3: Testing Course Report for All Departments
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report;
END;
/
--This test calls the course_report procedure without specifying a department. It displays all courses, their departments, available seats and the number of students who received A, B, C, D and F grades. It also shows the number of ungraded students.

--Test 4: Testing Course Report by Department
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report('Computer Science');
END;
/

--This test calls the course_report procedure with Computer Science as the department. It displays only Computer Science courses, their available seats and grade distribution. This helps confirm that the department filter is working correctly.

--Test 5: Testing Tuition Calculation Based on Credits

SELECT report_pkg.tuition_for_credits(10) AS TUITION
FROM DUAL;

--This test calls the tuition_for_credits function with 10 credits. The function multiplies the number of credits by the tuition fee per credit, which is RWF 150,000. It then displays the total tuition amount.
--
--Test 6: Testing Tuition for a Student with No Active Enrollments
SELECT report_pkg.tuition_for_student(9999) AS TUITION
FROM DUAL;

--Test 8: Testing Tuition with NULL Credits

SELECT report_pkg.tuition_for_credits(NULL) AS TUITION
FROM DUAL;
--This test checks whether the tuition function safely handles a missing credit value. The NVL function replaces NULL with zero, so the tuition result should be zero.
--Test 9: Testing Tuition for a Student with Active Enrollments
SELECT report_pkg.tuition_for_student(1003) AS TUITION
FROM DUAL;

--This test checks the tuition amount for student 1003. The function calculates the total credits from active enrollments and multiplies them by RWF 150,000.
