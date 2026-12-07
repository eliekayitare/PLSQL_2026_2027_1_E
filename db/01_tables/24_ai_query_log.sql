-- AI_QUERY_LOG (support): every question asked, the view used, the facts sent and the answer.
CREATE TABLE ai_query_log (
  query_id    NUMBER GENERATED ALWAYS AS IDENTITY
              CONSTRAINT pk_ai_query_log PRIMARY KEY,
  username    VARCHAR2(30)   NOT NULL,
  question    VARCHAR2(1000) NOT NULL,
  intent      VARCHAR2(40),
  view_used   VARCHAR2(30),
  facts_used  CLOB,
  answer      CLOB,
  prompt_id   NUMBER         CONSTRAINT fk_ai_query_log_prompt REFERENCES ai_prompt,
  refused     CHAR(1)        DEFAULT 'N' NOT NULL CONSTRAINT chk_ai_query_log_ref CHECK (refused IN ('Y','N')),
  asked_at    TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_ai_query_log_prompt ON ai_query_log (prompt_id);
COMMENT ON TABLE ai_query_log IS 'Log of Ask UHIS questions and answers';
