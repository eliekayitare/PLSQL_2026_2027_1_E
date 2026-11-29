-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9), with session counters
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, session counters, g_session_start,
--           g_semester (all in the body only)
-- Author  : SINGIZWA Benitha | ID: 27908
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

CREATE OR REPLACE PACKAGE registrar_pkg AS

  -- Enroll a student by course ID (R1-R4, R8)
  PROCEDURE enroll_student (p_student_id IN  NUMBER,
                            p_course_id  IN  NUMBER,
                            p_message    OUT VARCHAR2);

  -- Enroll a student by course code, e.g. 'CS202' (overload: VARCHAR2)
  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_code IN  VARCHAR2,
                            p_message     OUT VARCHAR2);

  -- Validate, round and store a score and its grade (R5, R6, R8)
  PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                          p_score         IN  NUMBER,
                          p_message       OUT VARCHAR2);

  -- Recalculate a student's GPA (R7, R8)
  PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                             p_old_gpa    OUT NUMBER,
                             p_new_gpa    OUT NUMBER);

  -- Print the counters of the current session (nothing is written to tables)
  PROCEDURE print_session_summary;

  -- Set the session counters back to zero
  PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

  -- -------------------------------------------------------------------
  -- Private package variables = SESSION STATE (one copy per session).
  -- Not in the specification, so no other program can change them.
  -- -------------------------------------------------------------------
  g_enrolled         PLS_INTEGER := 0;   -- students enrolled
  g_rejected         PLS_INTEGER := 0;   -- enrollments rejected
  g_scores_saved     PLS_INTEGER := 0;   -- scores saved
  g_scores_rejected  PLS_INTEGER := 0;   -- scores rejected
  g_gpa_updates      PLS_INTEGER := 0;   -- GPAs updated
  g_session_start    TIMESTAMP;          -- set by the initialization section
  g_semester         courses.semester%TYPE;  -- set by the initialization section

  -- ===========================================
  -- PROCEDURE: log_action   (PRIVATE)
  -- Purpose : writes one row to REGISTRAR_LOG; user and time come from the
  --           column defaults. Single logging point of the package.
  -- Params  : p_action     IN registrar_log.action%TYPE
  --           p_student_id IN registrar_log.student_id%TYPE
  --           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
  --           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
  -- Rules   : R8, R9 (no COMMIT)
  -- ===========================================
  PROCEDURE log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL
  ) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  -- ===========================================
  -- FUNCTION: can_enroll   (PRIVATE)
  -- Purpose : checks the enrollment rules, reports the first one that fails
  -- Params  : p_student_id IN students.student_id%TYPE
  --           p_course_id  IN courses.course_id%TYPE
  -- Returns : VARCHAR2: 'OK' or, in this order, 'STUDENT NOT FOUND',
  --           'STUDENT NOT ACTIVE', 'COURSE NOT FOUND', 'ALREADY ENROLLED',
  --           'COURSE FULL', 'GPA TOO LOW'
  -- Rules   : R1, R2, R3 (reg_util_pkg.seats_left), R4
  -- ===========================================
  FUNCTION can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
  ) RETURN VARCHAR2 IS
    v_status  students.status%TYPE;
    v_gpa     students.gpa%TYPE;
    v_code    courses.course_code%TYPE;
    v_exists  NUMBER;
  BEGIN
    -- the student must exist
    BEGIN
      SELECT status, gpa
      INTO   v_status, v_gpa
      FROM   students
      WHERE  student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;

    -- R1
    IF NVL(v_status, ' ') <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- the course must exist (a NULL course_id is "not found" as well)
    BEGIN
      SELECT course_code
      INTO   v_code
      FROM   courses
      WHERE  course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;

    -- R2: any existing enrollment row of this student in this course
    SELECT COUNT(*)
    INTO   v_exists
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;
    IF v_exists > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    -- R3
    IF NVL(reg_util_pkg.seats_left(p_course_id), 0) <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    -- R4: first digit of the course number is 5 (e.g. CS501)
    IF REGEXP_SUBSTR(v_code, '[0-9]') = reg_constants_pkg.c_advanced_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- ===========================================
  -- PROCEDURE: enroll_student (version 1, by course ID)
  -- Purpose : enrolls the student if can_enroll says 'OK'; otherwise
  --           inserts nothing, logs the rejection and returns the reason
  -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER,
  --           p_message OUT VARCHAR2
  --           'Enrolled: [name] in [course code] ([semester])'
  --           'Rejected: [reason]'
  -- Rules   : R1-R4 (through can_enroll), R8, R9
  -- Counters: g_enrolled or g_rejected
  -- ===========================================
  PROCEDURE enroll_student (
    p_student_id IN  NUMBER,
    p_course_id  IN  NUMBER,
    p_message    OUT VARCHAR2
  ) IS
    v_result VARCHAR2(30);
    v_code   courses.course_code%TYPE;
  BEGIN
    v_result := can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
      INSERT INTO enrollments
             (enrollment_id, student_id, course_id, enrollment_date, status, grade, score)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE,
              reg_constants_pkg.c_enrollment_active, NULL, NULL);

      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;

      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || g_semester || ')';
      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, p_message);
      g_enrolled := g_enrolled + 1;
    ELSE
      p_message := 'Rejected: ' || v_result;
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, v_result);
      g_rejected := g_rejected + 1;
    END IF;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN       -- safety net, same meaning as R2
      p_message := 'Rejected: ALREADY ENROLLED';
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id,
                 'ALREADY ENROLLED');
      g_rejected := g_rejected + 1;
  END enroll_student;

  -- ===========================================
  -- PROCEDURE: enroll_student (version 2, by course code)
  -- Purpose : finds the course_id from the code and CALLS version 1, so the
  --           enrollment logic exists only once
  -- Params  : p_student_id IN NUMBER, p_course_code IN VARCHAR2,
  --           p_message OUT VARCHAR2
  -- Rules   : same as version 1. An unknown code gives 'Rejected: COURSE NOT
  --           FOUND': the course_id stays NULL, and version 1 (through
  --           can_enroll) reports it, logs it and counts it. The student
  --           checks still come first, as in the required rule order.
  -- ===========================================
  PROCEDURE enroll_student (
    p_student_id  IN  NUMBER,
    p_course_code IN  VARCHAR2,
    p_message     OUT VARCHAR2
  ) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id
      INTO   v_course_id
      FROM   courses
      WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        v_course_id := NULL;         -- version 1 will answer COURSE NOT FOUND
    END;

    enroll_student(p_student_id, v_course_id, p_message);   -- NUMBER -> version 1
  END enroll_student;

  -- ===========================================
  -- PROCEDURE: record_score
  -- Purpose : validates, rounds and stores a score and its letter grade
  -- Params  : p_enrollment_id IN NUMBER, p_score IN NUMBER,
  --           p_message OUT VARCHAR2  (e.g. 'Score saved: 87.5 (B)')
  -- Rules   : R5 (range, reg_util_pkg.round_score), R6
  --           (reg_util_pkg.letter_grade), R8, R9
  -- Counters: g_scores_saved or g_scores_rejected
  -- ===========================================
  PROCEDURE record_score (
    p_enrollment_id IN  NUMBER,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2
  ) IS
    v_score      enrollments.score%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_grade      enrollments.grade%TYPE;
  BEGIN
    -- old score, student and course for the log; the enrollment may not exist
    BEGIN
      SELECT score, student_id, course_id
      INTO   v_old_score, v_student_id, v_course_id
      FROM   enrollments
      WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        NULL;   -- the UPDATE below reports SQL%ROWCOUNT = 0
    END;

    -- R5: range check
    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_min_score
       OR p_score > reg_constants_pkg.c_max_score THEN
      p_message := 'Rejected: score must be between '
                   || reg_constants_pkg.c_min_score || ' and '
                   || reg_constants_pkg.c_max_score;
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': invalid score '
                 || NVL(TO_CHAR(p_score), 'NULL'));
      g_scores_rejected := g_scores_rejected + 1;
      RETURN;
    END IF;

    v_score := reg_util_pkg.round_score(p_score);     -- R5
    v_grade := reg_util_pkg.letter_grade(v_score);    -- R6

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
      p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
      log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                 'Enrollment ' || p_enrollment_id || ' not found (score ' || p_score || ')');
      g_scores_rejected := g_scores_rejected + 1;
    ELSE
      p_message := 'Score saved: '
                   || TRIM(TRAILING '.' FROM TO_CHAR(v_score, 'FM990.9'))
                   || ' (' || v_grade || ')';
      log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': old score='
                 || NVL(TO_CHAR(v_old_score), 'NULL') || ', new score=' || v_score);
      g_scores_saved := g_scores_saved + 1;
    END IF;
  END record_score;

  -- ===========================================
  -- PROCEDURE: recalculate_gpa
  -- Purpose : GPA = average of graded scores / 25, rounded, max 4.00.
  --           Nothing changes when the student has no graded course.
  -- Params  : p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
  --           (unknown student: both OUT parameters are NULL)
  -- Rules   : R7, R8, R9
  -- Counters: g_gpa_updates (only when the GPA really changes)
  -- ===========================================
  PROCEDURE recalculate_gpa (
    p_student_id IN  NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
  ) IS
    v_avg NUMBER;
  BEGIN
    SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;

    -- AVG ignores NULL scores and is NULL when nothing is graded
    SELECT ROUND(AVG(score), 2)
    INTO   v_avg
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    score IS NOT NULL;

    IF v_avg IS NULL THEN
      p_new_gpa := p_old_gpa;
    ELSE
      p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                               reg_constants_pkg.c_gpa_decimals),
                         reg_constants_pkg.c_gpa_max);

      IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
        UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
        log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                   'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') || ' -> ' || p_new_gpa);
        g_gpa_updates := g_gpa_updates + 1;
      END IF;
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN       -- unknown student
      p_old_gpa := NULL;
      p_new_gpa := NULL;
  END recalculate_gpa;

  -- ===========================================
  -- PROCEDURE: print_session_summary
  -- Purpose : prints the session counters and the session start time
  --           (DBMS_OUTPUT only: nothing is written to the database)
  -- ===========================================
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- registrar_pkg session summary ---');
    DBMS_OUTPUT.PUT_LINE('Session started   : '
                         || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Semester          : ' || g_semester);
    DBMS_OUTPUT.PUT_LINE('Enrolled ' || g_enrolled
                         || ', Rejected ' || g_rejected
                         || ', Scores saved ' || g_scores_saved
                         || ', Scores rejected ' || g_scores_rejected
                         || ', GPA updates ' || g_gpa_updates);
  END print_session_summary;

  -- ===========================================
  -- PROCEDURE: reset_session
  -- Purpose : sets the five counters back to zero (start time is kept)
  -- ===========================================
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  END reset_session;

-- -----------------------------------------------------------------------
-- INITIALIZATION SECTION: runs ONCE per session, the first time any element
-- of registrar_pkg is used in that session (not at compile time, not at
-- every call).
-- -----------------------------------------------------------------------
BEGIN
  g_session_start := SYSTIMESTAMP;

  -- current semester: the latest one found in COURSES
  -- (MAX returns NULL, not an error, when the table is empty)
  SELECT MAX(semester) INTO g_semester FROM courses;
  g_semester := NVL(g_semester, 'Unknown semester');

  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SHOW ERRORS

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;
