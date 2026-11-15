introduction:
in this assignment 4,file 01_setup_and_baseline holds the phase 0,and the file 02_function.sql holds the phase1
the file 03_procedures.sql holds the phase3,the file 04_batch_and reports.sql holds the phase 4,
and the file 05_registration_day_test.sql holds the phase 55 

in my assignment i saw that fn_can_enroll returns VARCHAR2 instead of BOOLEAN.
fn_can_enroll has to report which rule failed. A BOOLEAN can only say “yes” or “no”,
 so the caller would have to run more checks to find out why. A text result carries the reason itself: 'OK', 
'STUDENT NOT FOUND', 'COURSE FULL', 'GPA TOO LOW' and so on. That is how pr_enroll_student produces its message (Rejected: COURSE FULL) 
and the details value in the log, with a single call and no repeated logic.

the lesson i learned in this assignment,it is how to use function and procedures
and also i learn on how to use cursors.i also look at how to use IN,OUT and INOUT 
parameters.moreover in this assignment i learned how to do the assignment in short 
time

challenges i faced:
my object was in the system schema
more errors
the work was difficult,and it required much time to handle the error i faced,it was also much
compared to the one we used to do.if i got much time i would have done
more than this











