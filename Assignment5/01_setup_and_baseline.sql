REGISTRAR_LOG already exists - kept
REGISTRAR_LOG_SEQ already exists - kept
ENROLLMENT_SEQ already exists - kept


PL/SQL procedure successfully completed.

=== Baseline 1: tuition for students 1001-1010 ===

STUDENT_ID STUDENT_NAME                                                                                          ACTIVE_ENROLLMENTS TOTAL_CREDITS    TUITION
---------- ----------------------------------------------------------------------------------------------------- ------------------ ------------- ----------
      1001 Alice Johnson                                                                                                          2             7    1050000
      1002 Bob Smith                                                                                                              0             0          0
      1003 Carol Williams                                                                                                         1             4     600000
      1004 David Brown                                                                                                            1             4     600000
      1005 Emma Davis                                                                                                             0             0          0
      1006 Frank Miller                                                                                                           1             3     450000
      1007 Grace Wilson                                                                                                           2             8    1200000
      1008 Henry Moore                                                                                                            1             3     450000
      1009 Irene Taylor                                                                                                           1             4     600000
      1010 Jack Anderson                                                                                                          1             3     450000

10 rows selected. 

=== Baseline 2: Computer Science grade distribution (R6, from score) ===

COURSE_COD    A_COUNT    B_COUNT    C_COUNT    D_COUNT    F_COUNT   UNGRADED
---------- ---------- ---------- ---------- ---------- ---------- ----------
CS101               1          3          2          2          0          1
CS201               1          1          5          1          0          0
CS202               2          0          3          1          0          1
CS203               0          2          3          0          0          2
CS501               1          2          3          0          0          2

=== Baseline 3: current standalone functions and procedures ===

OBJECT_NAME                                                                                                                      OBJECT_TYPE             STATUS 
-------------------------------------------------------------------------------------------------------------------------------- ----------------------- -------
FN_CAN_ENROLL                                                                                                                    FUNCTION                VALID  
FN_LETTER_GRADE                                                                                                                  FUNCTION                VALID  
FN_SEATS_LEFT                                                                                                                    FUNCTION                VALID  
FN_STUDENT_AVERAGE                                                                                                               FUNCTION                VALID  
FN_STUDENT_NAME                                                                                                                  FUNCTION                VALID  
PR_COURSE_REPORT                                                                                                                 PROCEDURE               VALID  
PR_ENROLL_STUDENT                                                                                                                PROCEDURE               VALID  
PR_LOG_ACTION                                                                                                                    PROCEDURE               VALID  
PR_RECALCULATE_ALL_GPAS                                                                                                          PROCEDURE               VALID  
PR_RECALCULATE_GPA                                                                                                               PROCEDURE               VALID  
PR_RECORD_SCORE                                                                                                                  PROCEDURE               VALID  
PR_ROUND_SCORE                                                                                                                   PROCEDURE               VALID  

12 rows selected. 

