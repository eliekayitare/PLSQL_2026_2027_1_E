-- UHIS phase 0.6: prove PL/SQL can reach Ollama
-- Run as URUGO_API:   sqlplus urugo_api@localhost:1521/XEPDB1 @db/00_setup/03_test_ollama.sql
-- Ollama must be running (ollama serve, or the tray app) with qwen2.5:3b pulled.
-- Expected: a JSON reply whose "response" field contains OK.

SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
  l_req  UTL_HTTP.req;
  l_resp UTL_HTTP.resp;
  l_body VARCHAR2(4000) :=
    '{"model":"qwen2.5:3b","prompt":"Reply with the word OK","stream":false}';
  l_buf  VARCHAR2(32767);
BEGIN
  UTL_HTTP.set_transfer_timeout(180);
  l_req := UTL_HTTP.begin_request('http://localhost:11434/api/generate', 'POST', 'HTTP/1.1');
  UTL_HTTP.set_header(l_req, 'Content-Type', 'application/json');
  UTL_HTTP.set_header(l_req, 'Content-Length', LENGTHB(l_body));
  UTL_HTTP.write_text(l_req, l_body);
  l_resp := UTL_HTTP.get_response(l_req);
  DBMS_OUTPUT.put_line('HTTP status: ' || l_resp.status_code);
  BEGIN
    LOOP
      UTL_HTTP.read_text(l_resp, l_buf, 32767);
      DBMS_OUTPUT.put_line(l_buf);
    END LOOP;
  EXCEPTION
    WHEN UTL_HTTP.end_of_body THEN
      UTL_HTTP.end_response(l_resp);
  END;
END;
/
EXIT
