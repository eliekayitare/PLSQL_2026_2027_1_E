"""Lost-report forecasting and forecast data access."""

from datetime import date

import oracledb

from backend.common.database import get_db_connection


def _next_month(value):
    if value.month == 12:
        return date(value.year + 1, 1, 1)
    return date(value.year, value.month + 1, 1)


def _linear_regression_forecast(values, target_index):
    count = len(values)
    if count == 0:
        return 0.0

    x_mean = (count - 1) / 2
    y_mean = sum(values) / count
    denominator = sum((index - x_mean) ** 2 for index in range(count))
    slope = (
        sum((index - x_mean) * (value - y_mean) for index, value in enumerate(values))
        / denominator
        if denominator
        else 0.0
    )
    return max(0.0, y_mean + slope * (target_index - x_mean))


def _moving_average_forecasts(values, horizon, window=3):
    history = list(values)
    forecasts = []

    for _ in range(horizon):
        recent = history[-window:]
        prediction = sum(recent) / len(recent)
        prediction = max(0.0, prediction)
        forecasts.append(prediction)
        history.append(prediction)

    return forecasts


def _build_lost_report_forecast(month_rows, current_month):
    result = {
        "available": False,
        "history": [],
        "methods": [],
        "forecasts": [],
        "selected_method": None,
        "warning": None,
        "test_months": 0,
        "recent_average": None,
        "history_months": 0,
    }

    if not month_rows or current_month is None:
        return result

    first_month = month_rows[0][0]
    first_month = date(first_month.year, first_month.month, 1)
    current_month = date(current_month.year, current_month.month, 1)
    counts_by_month = {
        date(month.year, month.month, 1): int(count or 0)
        for month, count in month_rows
    }

    month_values = []
    month_cursor = first_month
    while month_cursor <= current_month:
        month_values.append((month_cursor, counts_by_month.get(month_cursor, 0)))
        month_cursor = _next_month(month_cursor)

    values = [count for _, count in month_values]
    result["history"] = [
        {"month": month.strftime("%b %Y"), "count": count}
        for month, count in month_values[-12:]
    ]
    result["history_months"] = len(month_values)
    max_history_count = max((row["count"] for row in result["history"]), default=0)
    for row in result["history"]:
        row["width"] = round(row["count"] * 100 / max_history_count) if max_history_count else 0

    if len(values) < 5:
        return result

    test_months = min(12, len(values) - 3)
    test_start = len(values) - test_months
    moving_errors = []
    regression_errors = []

    for target_index in range(test_start, len(values)):
        training = values[:target_index]
        moving_prediction = sum(training[-3:]) / 3
        regression_prediction = _linear_regression_forecast(
            training,
            target_index,
        )
        actual = values[target_index]
        moving_errors.append(abs(actual - moving_prediction))
        regression_errors.append(abs(actual - regression_prediction))

    moving_mae = sum(moving_errors) / len(moving_errors)
    regression_mae = sum(regression_errors) / len(regression_errors)
    result["test_months"] = test_months
    result["methods"] = [
        {
            "name": "MOVING_AVG_3M",
            "mae": round(moving_mae, 1),
            "selected": moving_mae <= regression_mae,
        },
        {
            "name": "LINEAR_REGRESSION",
            "mae": round(regression_mae, 1),
            "selected": regression_mae < moving_mae,
        },
    ]

    selected_method = (
        "MOVING_AVG_3M" if moving_mae <= regression_mae else "LINEAR_REGRESSION"
    )
    result["selected_method"] = selected_method
    recent_average = sum(values[-3:]) / 3
    result["recent_average"] = round(recent_average, 1)

    if selected_method == "MOVING_AVG_3M":
        # Skip the current, incomplete month and forecast the next three full months.
        forecasts = _moving_average_forecasts(values, 4)[1:]
    else:
        forecasts = [
            _linear_regression_forecast(values, len(values) + step)
            for step in range(1, 4)
        ]

    forecast_month = _next_month(_next_month(current_month))
    forecast_months = []
    month_cursor = forecast_month
    for forecast in forecasts:
        forecast_months.append({
            "month": month_cursor.strftime("%b %Y"),
            "count": round(max(0.0, forecast)),
            "width": 0,
        })
        month_cursor = _next_month(month_cursor)

    result["forecasts"] = forecast_months
    max_forecast = max((row["count"] for row in result["forecasts"]), default=0)
    for row in result["forecasts"]:
        row["width"] = round(row["count"] * 100 / max_forecast) if max_forecast else 0

    if result["forecasts"][0]["count"] > recent_average:
        result["warning"] = (
            f"The selected forecast expects {result['forecasts'][0]['count']} lost reports "
            f"in {result['forecasts'][0]['month']}, above the recent three-month average of {recent_average:.1f}. "
            "Review reporting and triage capacity."
        )

    result["available"] = True
    return result


def _read_lost_report_forecast(cursor):
    cursor.execute(
        """
        SELECT TRUNC(INCIDENT_DATE, 'MM') AS INCIDENT_MONTH, COUNT(*) AS REPORT_COUNT
        FROM REPORTS
        WHERE UPPER(TRIM(REPORT_TYPE)) = 'LOST'
          AND INCIDENT_DATE < TRUNC(SYSDATE, 'MM')
          AND INCIDENT_DATE >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -60)
        GROUP BY TRUNC(INCIDENT_DATE, 'MM')
        ORDER BY INCIDENT_MONTH
        """
    )
    month_rows = cursor.fetchall()
    cursor.execute("SELECT ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -1) FROM DUAL")
    current_month = cursor.fetchone()[0]
    return _build_lost_report_forecast(month_rows, current_month)


def get_lost_report_forecast():
    connection = get_db_connection()

    try:
        with connection.cursor() as cursor:
            return _read_lost_report_forecast(cursor)
    finally:
        connection.close()


def format_lost_report_forecast_answer(prediction):
    if not prediction["available"]:
        available_months = len(prediction["history"])
        return (
            "I need at least five complete monthly periods of lost-report history "
            "to compare the 3-month moving average with linear regression. "
            f"The available history is {available_months} complete months."
        )

    methods = "; ".join(
        f"{method['name']} MAE {method['mae']} reports"
        for method in prediction["methods"]
    )
    forecasts = "; ".join(
        f"{forecast['month']}: {forecast['count']} lost reports"
        for forecast in prediction["forecasts"]
    )
    answer = (
        f"Compared the two methods over {prediction['test_months']} holdout months: "
        f"{methods}. The selected method is {prediction['selected_method']}. "
        f"Forecast: {forecasts}."
    )
    if prediction["warning"]:
        answer += f" Warning: {prediction['warning']}"
    return answer
