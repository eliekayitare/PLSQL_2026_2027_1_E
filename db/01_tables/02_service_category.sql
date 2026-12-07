-- SERVICE_CATEGORY: the 15 basic services of EICV7 section 5F, plus electricity.
-- service_group is the budget line a service belongs to.
CREATE TABLE service_category (
  service_category_id NUMBER GENERATED ALWAYS AS IDENTITY
                      CONSTRAINT pk_service_category PRIMARY KEY,
  code                VARCHAR2(30)  NOT NULL CONSTRAINT uq_service_category_code UNIQUE,
  name                VARCHAR2(80)  NOT NULL,
  service_group       VARCHAR2(10)  NOT NULL
                      CONSTRAINT chk_service_category_group CHECK (service_group IN
                        ('WATER','HEALTH','EDUCATION','MARKET','TRANSPORT','ADMIN','DIGITAL','ENERGY')),
  eicv_service_code   NUMBER(2)     CONSTRAINT uq_service_category_eicv UNIQUE
);
COMMENT ON TABLE service_category IS 'Basic services (EICV7 s5fq0 codes) grouped into budget lines';
