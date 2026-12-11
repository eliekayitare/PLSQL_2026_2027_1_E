CREATE OR REPLACE PACKAGE pkg_predict AS
    FUNCTION class_for_tvc (p_tvc IN NUMBER) RETURN NUMBER;

    FUNCTION estimate_tvc (p_minute_no IN NUMBER,
                           p_mq2   IN NUMBER, p_mq3   IN NUMBER, p_mq4   IN NUMBER, p_mq5   IN NUMBER,
                           p_mq135 IN NUMBER, p_mq136 IN NUMBER, p_mq137 IN NUMBER, p_mq138 IN NUMBER)
        RETURN NUMBER;

    FUNCTION minutes_to_spoil (p_session_id IN NUMBER) RETURN NUMBER;

    PROCEDURE train_and_evaluate (p_user_id IN NUMBER);

    PROCEDURE refresh_predictions (p_user_id IN NUMBER);
END pkg_predict;
/
