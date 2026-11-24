Student : Uwimpuhwe Luce Clemence

ID : 20251IMA036



HOW TO RUN

* one must have a freshly installed lab database without any error.
* run the files in ascending order (01-05)



MODULE ORGANISATION

* phase 0 : created registrar\_log, registrar\_log\_seq.
* phase 1 : created five functions and used one SQL to call them to see if they work
* phase 2 : created five procedures and tested them according the what the questions asked
* phase 3 : cursor for loop for calling pr\_recalculated\_gpa and explicit outer + parameter inner cursor for pr\_course\_report.
* phase 4 : one single run or transaction of registration day test and ending with rollback.





DESIGN DECISIONS

* fn\_can\_enroll returns varchar2 not Boolean because Boolean is used for pl/sql only not for sql
* pr\_round\_score uses in out so that callers see the rounded value (87.3 in 87.5 out)
* &#x20;parameters use %type in order to match the database columns



CHALLENGES \& LESSONS

* i kept getting the wrong result for T9 due the a trigger i had used previously in class, so i learned that triggers do still work even afterwards and can interfere with sql%rowcount.
* i got 70 enrollments instead of 75 due to the fact that in the previous assignment i run a code/query that deleted five rows.
* 

