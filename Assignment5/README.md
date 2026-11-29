readme.md



Packages.

* reg\_constants\_pkg : it has no dependencies ad it contains all the fixed rules values
* reg\_util\_pkg : it depends on reg\_constants+pkg and it contains pure functions and doesn't modify data
* registar\_pkg : depends on both reg\_constants\_pkg and reg\_util\_pkg, it handles the logics (enrollment, scores and gpa) 
* report\_pkg : depends on reg\_constants\_pkg and reg\_util\_pkg, it uses constants for tuition calculations and functions for formatting the final report outputs





Public elements

* enroll\_student, record\_score and tuition\_for\_student among others are public because the system must call them to do work and they are in the specification.



Private elements

* can\_enroll, log\_action are among others are private because they are in the body and 



Lessons learned and challenges

* the most challenging part was the making sure oracle resolves the overloading part. i learned that if two functions have the same parameter datatype oracle will throw an error, instead they must have different datatype i.e one must take number another must take varchar2



Answers to README questions asked



phase 1

* this package has no body because it contains only constants and they are no procedures, functions to run or calculate.
* if the tuition rate changes, one will only need to complie again the reg\_constants\_pkg specification.



phase 2

* oracle resolves overloading by checking the parameters and their datatype, if one passed a number it will run first version then if one passes varchar2 will run second version.



phase 3

* initialization runs once per session the first time an element of the package is referenced. when i opened a new session and called it, the initialization ran again and the counters were reset to 0.



phase 5

* the counter did not go back to zero because rollback only undoes the database transactions
* package body contains private implementations and logic which is hidden from external callers and since the specification didn't change, dependent objects don't need to recompile.
* 



