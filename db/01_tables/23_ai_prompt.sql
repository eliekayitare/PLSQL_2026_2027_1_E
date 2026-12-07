-- AI_PROMPT (support): the instructions sent to the AI model, versioned.
CREATE TABLE ai_prompt (
  prompt_id    NUMBER GENERATED ALWAYS AS IDENTITY
               CONSTRAINT pk_ai_prompt PRIMARY KEY,
  prompt_name  VARCHAR2(40)  NOT NULL,
  version_no   NUMBER(3)     DEFAULT 1 NOT NULL,
  prompt_text  CLOB          NOT NULL,
  is_active    CHAR(1)       DEFAULT 'Y' NOT NULL CONSTRAINT chk_ai_prompt_active CHECK (is_active IN ('Y','N')),
  created_at   TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT uq_ai_prompt UNIQUE (prompt_name, version_no)
);
COMMENT ON TABLE ai_prompt IS 'Versioned prompts for Ask UHIS';
