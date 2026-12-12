# Phase 07: Prediction and AI

## Objective
Predict future annual visitor demand in Rwanda, compare two prediction methods, and generate a warning to help tourism businesses prepare for changes in demand.

## Dataset
- Source table: `VISITOR_STATISTICS`
- Validated dataset: `STG_VISITORS_NATIONALITY`
- Historical period: 2008–2024
- Historical records: 17

## Prediction Methods
1. Three-Year Moving Average
2. Linear Regression

Both methods were evaluated using historical predictions from 2011 to 2024.

## Accuracy Comparison

| Method | Mean Absolute Error (MAE) |
|---|---:|
| Three-Year Moving Average | 28,257.31 |
| Linear Regression | 20,337.42 |

Linear Regression was selected because it achieved the lower MAE.

## Forecast
The selected model estimated:
- 2025: 121,182 visitors
- 2026: 126,043 visitors
- 2027: 130,903 visitors

These are model projections, not actual visitor counts.

## Demand Warning
The 2027 forecast was compared with the latest available actual count from 2024.

- Actual visitors in 2024: 150,525
- Predicted visitors in 2027: 130,903
- Projected change: -13.04%

The system generated:

`DEMAND DECLINE WARNING - REVIEW BUSINESS PLANS`

## Oracle Implementation
The procedure `PR_GENERATE_DEMAND_WARNING`:
- Checks authentication and `REVIEW_PREDICTIONS` permission.
- Validates the historical dataset.
- Calculates the forecast.
- Generates a demand warning.

## Security Testing
- Unauthenticated request: rejected.
- Data Officer request: rejected.
- Tourism Analyst request: successful.

## Limitations
- Only annual historical data was available.
- Actual 2025 and 2026 counts were unavailable in the database.
- Predictions are estimates and are not guaranteed actual visitor numbers.
- The 2020 decline may influence the regression trend.

## Conclusion
The system successfully compares two prediction methods and uses Linear Regression to forecast 130,903 visitors for 2027. It also generates a demand warning to support tourism business planning.