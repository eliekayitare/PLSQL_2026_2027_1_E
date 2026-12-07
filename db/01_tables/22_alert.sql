-- ALERT (support): messages written by triggers (budget, forecast, data).
CREATE TABLE alert (
  alert_id     NUMBER GENERATED ALWAYS AS IDENTITY
               CONSTRAINT pk_alert PRIMARY KEY,
  alert_type   VARCHAR2(10)  NOT NULL
               CONSTRAINT chk_alert_type CHECK (alert_type IN ('BUDGET','FORECAST','COVERAGE','DATA')),
  severity     VARCHAR2(8)   NOT NULL
               CONSTRAINT chk_alert_severity CHECK (severity IN ('INFO','WARNING','CRITICAL')),
  location_id  NUMBER        CONSTRAINT fk_alert_location REFERENCES location,
  scenario_id  NUMBER        CONSTRAINT fk_alert_scenario REFERENCES policy_scenario,
  message      VARCHAR2(400) NOT NULL,
  is_read      CHAR(1)       DEFAULT 'N' NOT NULL CONSTRAINT chk_alert_read CHECK (is_read IN ('Y','N')),
  created_at   TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_alert_location ON alert (location_id);
CREATE INDEX ix_alert_scenario ON alert (scenario_id);
COMMENT ON TABLE alert IS 'Alerts raised automatically by triggers';
