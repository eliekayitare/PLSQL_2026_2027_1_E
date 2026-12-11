SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED

DECLARE
    v_count NUMBER;
    v_tries NUMBER;
BEGIN
    FOR s IN (SELECT sid, serial# AS serial_no
              FROM   v$session
              WHERE  username IN ('COLDWATCH_PY', 'AI_READER_PY')) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || s.sid || ',' || s.serial_no || ''' IMMEDIATE';
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('Could not kill session ' || s.sid || ': ' || SQLERRM);
        END;
    END LOOP;

    FOR u IN (SELECT 'AI_READER_PY' AS username FROM dual
              UNION ALL
              SELECT 'COLDWATCH_PY' FROM dual) LOOP
        SELECT COUNT(*) INTO v_count FROM dba_users WHERE username = u.username;
        v_tries := 0;
        WHILE v_count > 0 AND v_tries < 10 LOOP
            BEGIN
                EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
                DBMS_OUTPUT.PUT_LINE('Dropped old schema ' || u.username);
                v_count := 0;
            EXCEPTION
                WHEN OTHERS THEN
                    v_tries := v_tries + 1;
                    DBMS_SESSION.SLEEP(2);
                    IF v_tries = 10 THEN
                        RAISE;
                    END IF;
            END;
        END LOOP;
    END LOOP;
END;
/

CREATE USER &cw_user IDENTIFIED BY "&cw_pass"
    DEFAULT TABLESPACE users QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE,
      CREATE TRIGGER, CREATE SEQUENCE TO &cw_user;

CREATE USER &ai_user IDENTIFIED BY "&ai_pass";
GRANT CREATE SESSION, CREATE PROCEDURE TO &ai_user;
GRANT EXECUTE ON sys.utl_http TO &ai_user;
GRANT EXECUTE ON sys.dbms_sql TO &ai_user;

PROMPT Schemas COLDWATCH_PY and AI_READER_PY created.
