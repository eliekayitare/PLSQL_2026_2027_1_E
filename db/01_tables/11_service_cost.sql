-- SERVICE_COST: unit costs used by simulations. Every value says where it comes from.
CREATE TABLE service_cost (
  service_cost_id     NUMBER GENERATED ALWAYS AS IDENTITY
                      CONSTRAINT pk_service_cost PRIMARY KEY,
  service_category_id NUMBER        NOT NULL CONSTRAINT fk_service_cost_category REFERENCES service_category,
  cost_type           VARCHAR2(20)  NOT NULL
                      CONSTRAINT chk_service_cost_type CHECK (cost_type IN
                        ('PER_CONNECTION','PER_HOUSEHOLD','PER_PERSON')),
  amount_rwf          NUMBER(14,2)  NOT NULL CONSTRAINT chk_service_cost_amt CHECK (amount_rwf > 0),
  source_note         VARCHAR2(200) NOT NULL,
  is_assumption       CHAR(1)       DEFAULT 'Y' NOT NULL
                      CONSTRAINT chk_service_cost_assump CHECK (is_assumption IN ('Y','N')),
  valid_from          DATE          DEFAULT TRUNC(SYSDATE) NOT NULL,
  CONSTRAINT uq_service_cost UNIQUE (service_category_id, cost_type, valid_from)
);
COMMENT ON TABLE service_cost IS 'Unit costs per service, each with its source or marked as an assumption';
