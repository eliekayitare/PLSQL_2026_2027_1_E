# Report notes

## Data cleaning
- Source: USGS Earthquake Catalog, M2.5+, downloaded month by month (API limit 20,000 rows per request).
- 165,506 rows read; 164,111 loaded; 1,395 rejected (NOT_EARTHQUAKE: mining explosions, quarry blasts, landslides...). Rule R2.
- Rejected rows are kept in EQ_REJECTS with the reason and a link to the raw row (raw_id).
- Different magnitude scales (mb, ml, md, mww, mwr, mw, mb_lg ...) kept as MAGNITUDE_TYPES; case unified (ml/ML).
- US states written as codes and full names: 10 codes (CA, NV, AK, HI, MX, OR, MT, NM, WA, ID) mapped to one region each through REGION_ALIASES.
- A few events have an unclear region label ("Ta"): kept, because time, location and magnitude are valid.
- Missing optional values (nst, gap) kept as NULL. Negative depths (down to about -3.4 km) are real and allowed (range -10 to 800).
- USGS files use LF line endings; Oracle on Windows expects CRLF, so the external table splits records on 0x'0A'.

## Results and prediction
- Risk computed for 542 regions: 38 CRITICAL, 62 HIGH, 43 MEDIUM, 399 LOW. Trigger (rule R7) created 457 preparedness plans automatically.
- Forecast test period 2025-12 to 2026-11, 60 regions: MAE moving average 2.067, linear regression 2.046 events/month. Regression chosen, but the two are almost tied, so forecasts are planning rates, not precise predictions.
- Russia: forecast 294 vs 99 in the last 12 months. Linear regression extends the aftershock burst after the M8.8 Kamchatka earthquake (July 2025). A known weakness of a straight-line trend.

## Limitations
- Ocean regions such as the Mid-Atlantic Ridge are rated CRITICAL, but nobody lives there. The risk score measures seismic hazard (how active the ground is), not how many people could be affected. Improvement: add public population data (e.g. World Bank) to weight risk by exposure.
- The system does not predict individual earthquakes (time, place, magnitude); it estimates rates for preparedness planning.
