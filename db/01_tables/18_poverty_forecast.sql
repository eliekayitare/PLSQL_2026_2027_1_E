-- POVERTY_FORECAST: predicted poverty rate of a district, by two methods.
-- Trigger T6 writes an ALERT when a district's selected forecast rises above the threshold.
CREATE TABLE poverty_forecast (
  forecast_id     NUMBER GENERATED ALWAYS AS IDENTITY
                  CONSTRAINT pk_poverty_forecast PRIMARY KEY,
  location_id     NUMBER        NOT NULL CONSTRAINT fk_poverty_forecast_location REFERENCES location,
  method          VARCHAR2(15)  NOT NULL
                  CONSTRAINT chk_poverty_forecast_method CHECK (method IN ('LINEAR','RELATIVE_CHANGE')),
  base_year       NUMBER(4)     NOT NULL,
  target_year     NUMBER(4)     NOT NULL,
  forecast_rate   NUMBER(5,2)   NOT NULL CONSTRAINT chk_poverty_forecast_rate CHECK (forecast_rate BETWEEN 0 AND 100),
  backtest_error  NUMBER(6,3)   CONSTRAINT chk_poverty_forecast_err CHECK (backtest_error >= 0),
  is_selected     CHAR(1)       DEFAULT 'N' NOT NULL
                  CONSTRAINT chk_poverty_forecast_sel CHECK (is_selected IN ('Y','N')),
  -- a backtest row predicts a round that is already known; actual_rate is that known rate
  is_backtest     CHAR(1)       DEFAULT 'N' NOT NULL
                  CONSTRAINT chk_poverty_forecast_bt CHECK (is_backtest IN ('Y','N')),
  actual_rate     NUMBER(5,2)   CONSTRAINT chk_poverty_forecast_actual CHECK (actual_rate BETWEEN 0 AND 100),
  created_at      TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT chk_poverty_forecast_years CHECK (target_year > base_year),
  CONSTRAINT uq_poverty_forecast UNIQUE (location_id, method, target_year)
);
COMMENT ON TABLE poverty_forecast IS 'District poverty forecasts, two methods compared';
