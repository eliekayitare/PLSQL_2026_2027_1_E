4.1 Tuition functions. 




-- =========================================================
-- PACKAGE: report_pkg
-- Purpose: Calculate student tuition and tuition by credits
-- Public:
--   tuition_for_student
--   tuition_for_credits
-- Rule: R10 - Tuition is based on Active enrollment credits
-- Rate: 150,000 RWF per credit
-- Author: Umuhoza Chanisse | ID: 27769
-- =========================================================


-- =========================================================
-- PACKAGE SPECIFICATION
-- =========================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- -----------------------------------------------------
    -- Function: tuition_for_student
    -- Purpose : Calculate tuition for one student
    -- Parameter: p_student_id - Student ID
    -- Returns  : Total tuition in RWF
    -- Rule     : R10 - Active enrollments only
    -- -----------------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER;


    -- -----------------------------------------------------
    -- Function: tuition_for_credits
    -- Purpose : Calculate tuition from total credits
    -- Parameter: p_credits - Number of credits
    -- Returns  : Tuition in RWF
    -- Rule     : Apply the tuition rate constant
    -- -----------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER;

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg;


-- =========================================================
-- PACKAGE BODY
-- =========================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- -----------------------------------------------------
    -- Function: tuition_for_credits
    -- Purpose : Multiply credits by the tuition rate
    -- Parameter: p_credits - Number of credits
    -- Returns  : Tuition in RWF
    -- Rule     : Use reg_constants_pkg tuition constant
    -- -----------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- -----------------------------------------------------
    -- Function: tuition_for_student
    -- Purpose : Calculate tuition for a student's
    --           Active enrollments
    -- Parameter: p_student_id - Student ID
    -- Returns  : Total tuition in RWF
    -- Rule     : R10 - Count Active enrollment credits only
    -- Calls    : tuition_for_credits
    -- -----------------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = 'Active';

        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg;







-- =========================================================
-- PHASE 4.1: TESTING AND VERIFICATION
-- Purpose: Verify tuition calculations and package status
-- =========================================================


SELECT report_pkg.tuition_for_credits(3) AS tuition
FROM dual;

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    report_pkg.tuition_for_student(s.student_id) AS tuition
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS total_credits,

    NVL(SUM(c.credits), 0) * 150000 AS phase0_tuition,

    report_pkg.tuition_for_student(s.student_id)
        AS package_tuition,

    CASE
        WHEN NVL(SUM(c.credits), 0) * 150000 =
             report_pkg.tuition_for_student(s.student_id)
        THEN 'MATCH'
        ELSE 'MISMATCH'
    END AS comparison

FROM students s

LEFT JOIN enrollments e
    ON s.student_id = e.student_id
    AND e.status = 'Active'

LEFT JOIN courses c
    ON e.course_id = c.course_id

WHERE s.student_id BETWEEN 1001 AND 1010

GROUP BY
    s.student_id,
    s.first_name,
    s.last_name

ORDER BY s.student_id;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;






4.2 student_transcript(p_student_id IN NUMBER).





SET SERVEROUTPUT ON;

-- =========================================================
-- PACKAGE : report_pkg
-- Purpose : Tuition calculations and student reports
-- Public  : tuition_for_student
--           tuition_for_credits
--           student_transcript
-- Author  : Umuhoza Chanisse | ID: 27769
-- =========================================================


-- =========================================================
-- PART 1: PACKAGE SPECIFICATION
-- =========================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculate tuition for a student
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    -- Calculate tuition for a given number of credits
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Display a student's academic transcript
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

END report_pkg;
/

-- =========================================================
-- PART 2: PACKAGE BODY
-- =========================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS


    -- =====================================================
    -- FUNCTION : tuition_for_credits
    -- Purpose  : Calculate tuition using credit hours
    -- Parameter: p_credits IN NUMBER
    -- Returns  : Tuition amount in RWF
    -- Rule     : R10
    -- =====================================================

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN

        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;

    END tuition_for_credits;


    -- =====================================================
    -- FUNCTION : tuition_for_student
    -- Purpose  : Calculate tuition for a student's
    --            Active enrollments
    -- Parameter: p_student_id IN NUMBER
    -- Returns  : Total tuition in RWF
    -- Rule     : R10
    -- =====================================================

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER := 0;

    BEGIN

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
          ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status =
              reg_constants_pkg.c_enrollment_status_active;

        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;


    -- =====================================================
    -- PROCEDURE : student_transcript
    -- Purpose   : Display a student's academic transcript
    -- Parameter : p_student_id IN NUMBER
    -- Output    : Course details, GPA, total credits
    --             and tuition
    -- Rules     : R6, R7, R10
    -- =====================================================

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;

    BEGIN

        -- Get student name and GPA
        SELECT reg_util_pkg.student_name(p_student_id),
               gpa
        INTO v_student_name,
             v_gpa
        FROM students
        WHERE student_id = p_student_id;


        -- Print transcript heading
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('           STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE('Student ID   : ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name : ' || v_student_name);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('COURSE DETAILS');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');


        -- Cursor FOR LOOP over student's Active enrollments
        FOR rec IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score
            FROM enrollments e
            JOIN courses c
              ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status =
                  reg_constants_pkg.c_enrollment_status_active
            ORDER BY c.course_code
        )
        LOOP

            -- Display course code
            DBMS_OUTPUT.PUT_LINE(
                'Course Code : ' || rec.course_code
            );

            -- Display course name
            DBMS_OUTPUT.PUT_LINE(
                'Course Name : ' || rec.course_name
            );

            -- Display credits
            DBMS_OUTPUT.PUT_LINE(
                'Credits     : ' || rec.credits
            );

            -- Display score or Not graded
            DBMS_OUTPUT.PUT_LINE(
                'Score       : ' ||
                NVL(TO_CHAR(rec.score), 'Not graded')
            );

            -- Calculate and display letter grade
            DBMS_OUTPUT.PUT_LINE(
                'Grade       : ' ||
                NVL(reg_util_pkg.letter_grade(rec.score), 'Not graded')
            );

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');

            -- Calculate total credits
            v_total_credits := v_total_credits + rec.credits;

        END LOOP;


        -- Calculate student's tuition
        v_tuition := tuition_for_student(p_student_id);


        -- Display academic summary
        DBMS_OUTPUT.PUT_LINE('ACADEMIC SUMMARY');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'GPA           : ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Credits : ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Tuition : ' ||
            reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE('========================================');


    EXCEPTION

        WHEN NO_DATA_FOUND THEN

            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );

    END student_transcript;


END report_pkg;
/

-- =========================================================
-- PART 3: CHECK PACKAGE COMPILATION
-- =========================================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;


-- =========================================================
-- PART 4: CHECK COMPILATION ERRORS
-- =========================================================

SELECT line,
       position,
       text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY sequence;


-- =========================================================
-- PART 5: TEST STUDENT TRANSCRIPT
-- =========================================================

BEGIN
    report_pkg.student_transcript(1019);
END;
/









4.3 course_report(p_department IN VARCHAR2 DEFAULT NULL). 





-- =========================================================
-- PACKAGE : report_pkg
-- Purpose : Tuition calculations and student reports
-- Public  : tuition_for_student
--           tuition_for_credits
--           student_transcript
--           course_report
-- Author  : Umuhoza Chanisse | ID: 27769
-- =========================================================



CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    ---------------------------------------------------------
    -- 4.1: Tuition for credits
    ---------------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    ---------------------------------------------------------
    -- 4.1: Tuition for a student
    ---------------------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status =
              reg_constants_pkg.c_enrollment_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    ---------------------------------------------------------
    -- 4.2: Student transcript
    ---------------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name  VARCHAR2(200);
        v_gpa           NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER;

    BEGIN
        v_student_name :=
            reg_util_pkg.student_name(p_student_id);

        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ID   : ' || p_student_id
        );
        DBMS_OUTPUT.PUT_LINE(
            'Student Name : ' || v_student_name
        );

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------'
        );

        FOR r IN (
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status =
                  reg_constants_pkg.c_enrollment_status_active
            ORDER BY c.course_code
        )
        LOOP
            v_total_credits :=
                v_total_credits + r.credits;

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(
                    reg_util_pkg.letter_grade(r.score),
                    'Not graded'
                )
            );
        END LOOP;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------'
        );
        DBMS_OUTPUT.PUT_LINE(
            'GPA            : ' ||
            NVL(TO_CHAR(v_gpa), 'Not available')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Total Credits  : ' || v_total_credits
        );
        DBMS_OUTPUT.PUT_LINE(
            'Total Tuition  : ' ||
            reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );
    END student_transcript;


    ---------------------------------------------------------
    -- 4.3: Course report
    ---------------------------------------------------------
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS

        -- Explicit cursor for courses
        CURSOR c_courses IS
            SELECT
                course_id,
                course_code,
                course_name,
                department,
                max_students
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY department, course_code;


        -- Parameterized cursor for all enrollments
        CURSOR c_enrollments(
            p_course_id IN NUMBER
        )
        IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;


        v_score          enrollments.score%TYPE;

        v_a_count        NUMBER;
        v_b_count        NUMBER;
        v_c_count        NUMBER;
        v_d_count        NUMBER;
        v_f_count        NUMBER;
        v_ungraded_count NUMBER;
        v_total_count    NUMBER;
        v_seats_left     NUMBER;

        v_course_id      courses.course_id%TYPE;
        v_course_code    courses.course_code%TYPE;
        v_course_name    courses.course_name%TYPE;
        v_department     courses.department%TYPE;
        v_max_students   courses.max_students%TYPE;

    BEGIN

        DBMS_OUTPUT.PUT_LINE(
            '=============================================================='
        );
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL')
        );
        DBMS_OUTPUT.PUT_LINE(
            '=============================================================='
        );

        OPEN c_courses;

        LOOP

            FETCH c_courses
            INTO
                v_course_id,
                v_course_code,
                v_course_name,
                v_department,
                v_max_students;

            EXIT WHEN c_courses%NOTFOUND;

            -- Reset counters for each course
            v_a_count        := 0;
            v_b_count        := 0;
            v_c_count        := 0;
            v_d_count        := 0;
            v_f_count        := 0;
            v_ungraded_count := 0;
            v_total_count    := 0;

            OPEN c_enrollments(v_course_id);

            LOOP

                FETCH c_enrollments INTO v_score;

                EXIT WHEN c_enrollments%NOTFOUND;

                v_total_count := v_total_count + 1;

                IF v_score IS NULL THEN

                    v_ungraded_count :=
                        v_ungraded_count + 1;

                ELSE

                    CASE reg_util_pkg.letter_grade(v_score)

                        WHEN 'A' THEN
                            v_a_count := v_a_count + 1;

                        WHEN 'B' THEN
                            v_b_count := v_b_count + 1;

                        WHEN 'C' THEN
                            v_c_count := v_c_count + 1;

                        WHEN 'D' THEN
                            v_d_count := v_d_count + 1;

                        WHEN 'F' THEN
                            v_f_count := v_f_count + 1;

                    END CASE;

                END IF;

            END LOOP;

            CLOSE c_enrollments;

            -- Calculate available seats
            v_seats_left :=
                reg_util_pkg.seats_left(v_course_id);

            -- Display course information
            DBMS_OUTPUT.PUT_LINE(
                '--------------------------------------------------------------'
            );

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_course_code ||
                ' - ' || v_course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_department
            );

            DBMS_OUTPUT.PUT_LINE(
                'Maximum Students: ' || v_max_students
            );

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_a_count ||
                ' | B: ' || v_b_count ||
                ' | C: ' || v_c_count ||
                ' | D: ' || v_d_count ||
                ' | F: ' || v_f_count ||
                ' | Ungraded: ' || v_ungraded_count
            );

            DBMS_OUTPUT.PUT_LINE(
                'Total Enrollments: ' || v_total_count
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' || v_seats_left
            );

        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE(
            '=============================================================='
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;

            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;

    END course_report;

END report_pkg;
/

---------------------------------------------------------
-- VERIFY PACKAGE STATUS
---------------------------------------------------------
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

---------------------------------------------------------
-- CHECK COMPILATION ERRORS
---------------------------------------------------------
SELECT
    line,
    position,
    text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY sequence;

---------------------------------------------------------
-- TEST COMPUTER SCIENCE REPORT
---------------------------------------------------------
BEGIN
    report_pkg.course_report('Computer Science');
END;
/

---------------------------------------------------------
-- TEST ALL DEPARTMENTS
---------------------------------------------------------
BEGIN
    report_pkg.course_report();
END;
/


