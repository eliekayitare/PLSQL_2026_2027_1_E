CREATE OR REPLACE PACKAGE pkg_assistant AS
    PROCEDURE ask (p_user_id IN NUMBER, p_question IN VARCHAR2);
END pkg_assistant;
/
