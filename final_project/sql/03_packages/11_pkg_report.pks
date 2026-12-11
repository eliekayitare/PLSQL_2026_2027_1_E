CREATE OR REPLACE PACKAGE pkg_report AS
    PROCEDURE q1 (p_user_id IN NUMBER);
    PROCEDURE q2 (p_user_id IN NUMBER);
    PROCEDURE q3 (p_user_id IN NUMBER);
    PROCEDURE q4 (p_user_id IN NUMBER);
    PROCEDURE q5 (p_user_id IN NUMBER);
    PROCEDURE q6 (p_user_id IN NUMBER);
    PROCEDURE q7 (p_user_id IN NUMBER);
    PROCEDURE findings (p_user_id IN NUMBER);
    PROCEDURE models (p_user_id IN NUMBER);
    PROCEDURE help;
END pkg_report;
/
