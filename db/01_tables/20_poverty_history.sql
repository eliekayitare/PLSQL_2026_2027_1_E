-- POVERTY_HISTORY (support): district poverty rate per EICV round, from the published reports.
-- Input of the forecast.
CREATE TABLE poverty_history (
  history_id    NUMBER GENERATED ALWAYS AS IDENTITY
                CONSTRAINT pk_poverty_history PRIMARY KEY,
  location_id   NUMBER        NOT NULL CONSTRAINT fk_poverty_history_location REFERENCES location,
  eicv_round    NUMBER(1)     NOT NULL CONSTRAINT chk_poverty_history_round CHECK (eicv_round BETWEEN 1 AND 9),
  survey_period VARCHAR2(7)   NOT NULL,
  mid_year      NUMBER(4)     NOT NULL,
  poverty_rate  NUMBER(5,2)   NOT NULL CONSTRAINT chk_poverty_history_rate CHECK (poverty_rate BETWEEN 0 AND 100),
  source        VARCHAR2(200) NOT NULL,
  -- EICV7 introduced a new poverty line; NISR re-modelled EICV5 on it (D17). Two series,
  -- never mixed: the old line (EICV3-5) for the backtest, the new line (EICV5-7) for the forecast.
  poverty_line  VARCHAR2(8)   DEFAULT 'OLD_2014' NOT NULL
                CONSTRAINT chk_poverty_history_line CHECK (poverty_line IN ('OLD_2014','NEW_2024')),
  CONSTRAINT uq_poverty_history UNIQUE (location_id, eicv_round, poverty_line)
);
COMMENT ON TABLE poverty_history IS 'Published district poverty rates per EICV round';
