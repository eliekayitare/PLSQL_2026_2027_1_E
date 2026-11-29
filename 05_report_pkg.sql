
-- Task to do : report_pkg
-- PURPOSE : Compute tuition and print formatted student transcripts and
CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits <= 0 THEN
            RETURN 0;
        END IF;

        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 0;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c
            ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- Purpose : Print a student's enrollments, GPA, total credits, and
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_grade_disp    VARCHAR2(10);
        v_score_disp    VARCHAR2(20);

        CURSOR c_enroll IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status
              FROM enrollments e
              JOIN courses c
                ON c.course_id = e.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code;
    BEGIN
        BEGIN
            SELECT gpa
              INTO v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('=== Transcript: ' ||
                             reg_util_pkg.student_name(p_student_id) ||
                             ' (ID ' || p_student_id || ') ===');

        FOR r_rec IN c_enroll LOOP
            IF r_rec.score IS NULL THEN
                v_score_disp := 'Not graded';
                v_grade_disp := '-';
            ELSE
                v_score_disp := TO_CHAR(r_rec.score, 'FM990.0');
                v_grade_disp := reg_util_pkg.letter_grade(r_rec.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                r_rec.course_code || ' | ' ||
                r_rec.course_name || ' | Credits: ' || r_rec.credits ||
                ' | Score: ' || v_score_disp ||
                ' | Grade: ' || v_grade_disp
            );

            IF r_rec.status = reg_constants_pkg.c_status_active THEN
                v_total_credits := v_total_credits + NVL(r_rec.credits, 0);
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || TO_CHAR(NVL(v_gpa, 0), 'FM0.00') ||
            ' | Active Credits: ' || v_total_credits ||
            ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
    END student_transcript;

    -- Purpose : Print course enrollment availability and grade distribution
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name
              FROM courses
             WHERE p_department IS NULL
                OR UPPER(course_code) LIKE UPPER(p_department) || '%'
             ORDER BY course_code;

        CURSOR c_scores(cp_course_id NUMBER) IS
            SELECT score
              FROM enrollments
             WHERE course_id = cp_course_id;

        v_course c_courses%ROWTYPE;
        v_score  enrollments.score%TYPE;
        v_grade  VARCHAR2(2);
        v_a_cnt  PLS_INTEGER;
        v_b_cnt  PLS_INTEGER;
        v_c_cnt  PLS_INTEGER;
        v_d_cnt  PLS_INTEGER;
        v_f_cnt  PLS_INTEGER;
        v_u_cnt  PLS_INTEGER;
    BEGIN
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_a_cnt := 0;
            v_b_cnt := 0;
            v_c_cnt := 0;
            v_d_cnt := 0;
            v_f_cnt := 0;
            v_u_cnt := 0;

            OPEN c_scores(v_course.course_id);
            LOOP
                FETCH c_scores INTO v_score;
                EXIT WHEN c_scores%NOTFOUND;

                IF v_score IS NULL THEN
                    v_u_cnt := v_u_cnt + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(v_score);
                    CASE v_grade
                        WHEN 'A' THEN v_a_cnt := v_a_cnt + 1;
                        WHEN 'B' THEN v_b_cnt := v_b_cnt + 1;
                        WHEN 'C' THEN v_c_cnt := v_c_cnt + 1;
                        WHEN 'D' THEN v_d_cnt := v_d_cnt + 1;
                        ELSE v_f_cnt := v_f_cnt + 1;
                    END CASE;
                END IF;
            END LOOP;
            CLOSE c_scores;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code ||
                ' | Seats Left: ' || NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), 'N/A') ||
                ' | A:' || v_a_cnt ||
                ' B:' || v_b_cnt ||
                ' C:' || v_c_cnt ||
                ' D:' || v_d_cnt ||
                ' F:' || v_f_cnt ||
                ' Ungraded:' || v_u_cnt
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;
END report_pkg;
/

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS pkg_tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition
  FROM students s
 WHERE s.student_id BETWEEN 1001 AND 1010
 ORDER BY s.student_id;

BEGIN
    report_pkg.course_report('CS');
    report_pkg.student_transcript(1001);
END;
/