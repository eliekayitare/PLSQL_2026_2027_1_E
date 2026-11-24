-- 05_report_pkg.sql
-- PACKAGE: report_pkg
-- Purpose: Tuition calculations, student transcripts, and course reports (R6, R7, R10)
-- Public: tuition_for_student, tuition_for_credits,
--         student_transcript, course_report
-- Author: Gisele Ihimbazwe  ID: 28390

CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    -- Purpose: Compute tuition amount for a given number of credits using R10 rate
    -- Parameters: p_credits (IN NUMBER)
    -- Rules: R10 (via reg_constants_pkg.c_tuition_per_credit)
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits <= 0 THEN
            RETURN 0;
        END IF;

        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- Purpose: Compute tuition for a student's Active enrollments via tuition_for_credits
    -- Parameters: p_student_id (IN NUMBER)
    -- Rules: R10 (via c_status_active and tuition_for_credits)
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 0;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
        INTO   v_total_credits
        FROM   enrollments e
        JOIN   courses c
               ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
          AND  e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- Purpose: Print a student's enrollments, GPA, total credits, and formatted tuition
    -- Parameters: p_student_id (IN NUMBER)
    -- Rules: R6, R7, R10 (uses cursor FOR loop and reg_util_pkg)
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER := 0;
        v_score_txt     VARCHAR2(30);
        v_grade_txt     VARCHAR2(10);

        CURSOR c_enrollments IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score
            FROM   enrollments e
            JOIN   courses c
                   ON c.course_id = e.course_id
            WHERE  e.student_id = p_student_id
            ORDER  BY c.course_code;
    BEGIN
        BEGIN
            SELECT NVL(gpa, 0)
            INTO   v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('=== Transcript: ' || reg_util_pkg.student_name(p_student_id) ||
                             ' (ID: ' || p_student_id || ') ===');

        FOR rec IN c_enrollments LOOP
            IF rec.score IS NULL THEN
                v_score_txt := 'Not graded';
                v_grade_txt := '-';
            ELSE
                v_score_txt := TO_CHAR(reg_util_pkg.round_score(rec.score), 'FM990.0');
                v_grade_txt := NVL(reg_util_pkg.letter_grade(rec.score), '-');
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                rec.course_code || ' | ' ||
                rec.course_name || ' | Credits: ' || NVL(rec.credits, 0) ||
                ' | Score: ' || v_score_txt || ' | Grade: ' || v_grade_txt
            );

            v_total_credits := v_total_credits + NVL(rec.credits, 0);
        END LOOP;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('GPA          : ' || TO_CHAR(v_gpa, 'FM990.00'));
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition      : ' || reg_util_pkg.format_rwf(v_tuition));
    END student_transcript;

    -- Purpose: Print course summary, remaining seats, and grade distribution by department
    -- Parameters: p_department (IN VARCHAR2 DEFAULT NULL)
    -- Rules: R6 (uses explicit outer cursor, parameterized inner cursor, and reg_util_pkg)
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT c.course_id,
                   c.course_code,
                   c.course_name
            FROM   courses c
            WHERE  p_department IS NULL
               OR  UPPER(c.course_code) LIKE UPPER(p_department) || '%'
               OR  UPPER(c.course_name) LIKE '%' || UPPER(p_department) || '%'
            ORDER  BY c.course_code;

        CURSOR c_course_scores(cp_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = cp_course_id;

        v_course_rec c_courses%ROWTYPE;
        v_score      enrollments.score%TYPE;
        v_grade      VARCHAR2(5);
        v_cnt_a      NUMBER;
        v_cnt_b      NUMBER;
        v_cnt_c      NUMBER;
        v_cnt_d      NUMBER;
        v_cnt_f      NUMBER;
        v_cnt_ungr   NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Course Report (' || NVL(p_department, 'ALL DEPARTMENTS') || ') ===');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course_rec;
            EXIT WHEN c_courses%NOTFOUND;

            v_cnt_a    := 0;
            v_cnt_b    := 0;
            v_cnt_c    := 0;
            v_cnt_d    := 0;
            v_cnt_f    := 0;
            v_cnt_ungr := 0;

            OPEN c_course_scores(v_course_rec.course_id);
            LOOP
                FETCH c_course_scores INTO v_score;
                EXIT WHEN c_course_scores%NOTFOUND;

                v_grade := reg_util_pkg.letter_grade(v_score);
                IF v_grade IS NULL THEN
                    v_cnt_ungr := v_cnt_ungr + 1;
                ELSIF v_grade = 'A' THEN
                    v_cnt_a := v_cnt_a + 1;
                ELSIF v_grade = 'B' THEN
                    v_cnt_b := v_cnt_b + 1;
                ELSIF v_grade = 'C' THEN
                    v_cnt_c := v_cnt_c + 1;
                ELSIF v_grade = 'D' THEN
                    v_cnt_d := v_cnt_d + 1;
                ELSE
                    v_cnt_f := v_cnt_f + 1;
                END IF;
            END LOOP;
            CLOSE c_course_scores;

            DBMS_OUTPUT.PUT_LINE(
                v_course_rec.course_code || ' (' || v_course_rec.course_name || ')' ||
                ' | Seats Left: ' || NVL(TO_CHAR(reg_util_pkg.seats_left(v_course_rec.course_id)), 'N/A') ||
                ' | A:' || v_cnt_a ||
                ' B:' || v_cnt_b ||
                ' C:' || v_cnt_c ||
                ' D:' || v_cnt_d ||
                ' F:' || v_cnt_f ||
                ' Ungraded:' || v_cnt_ungr
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;
END report_pkg;
/

-- 4.1 Comparison query for students 1001 to 1010 vs Phase 0 tuition baseline
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS tuition_num,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS tuition_formatted
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER  BY s.student_id;