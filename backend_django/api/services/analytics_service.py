"""Delivery analytics, Olist CSV fallback, and scikit-learn transit-day prediction service."""
from __future__ import annotations

import math
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd
from django.conf import settings
from sklearn.ensemble import RandomForestRegressor
from sklearn.linear_model import LinearRegression
from sklearn.metrics import mean_absolute_error, mean_squared_error, r2_score
from sklearn.model_selection import train_test_split

from api.services import oracle_service

_DATASET_DIR = Path(settings.BASE_DIR).parent / 'DataSet Brazillian Ecommerce By Olist'
_FEATURE_COLS = [
    'weight_g',
    'price',
    'freight_value',
    'same_state',
    'promised_days',
    'purchase_dow',
    'purchase_month',
]


def _load_oracle_analytics_views(user: dict[str, Any]) -> tuple[list[dict[str, Any]], list[dict[str, Any]], list[dict[str, Any]]]:
    """Query Oracle read-only analytics views with seller scoping when role is SELLER."""
    role = user['user_role']
    entity_id = user.get('entity_id')

    delay_stats = oracle_service.fetch_all(
        """
        SELECT category_name, buyer_state, seller_state, total_orders, avg_delivery_days, late_orders, avg_review_score
        FROM v_delivery_delay_stats
        ORDER BY total_orders DESC
        FETCH FIRST 100 ROWS ONLY
        """
    )
    monthly_trends = oracle_service.fetch_all(
        """
        SELECT order_month, SUM(order_count) AS order_count,
               ROUND(AVG(avg_handover_hours), 2) AS avg_handover_hours,
               ROUND(AVG(avg_transit_days), 2) AS avg_transit_days
        FROM v_monthly_fulfillment_trends
        GROUP BY order_month
        ORDER BY order_month ASC
        FETCH FIRST 24 ROWS ONLY
        """
    )
    if role == 'SELLER' and entity_id is not None:
        seller_sla = oracle_service.fetch_all(
            """
            SELECT seller_id, shop_name, seller_state, seller_status, monthly_strikes,
                   total_orders, late_handovers, total_fines
            FROM v_seller_sla_summary
            WHERE seller_id = :eid
            """,
            {'eid': int(entity_id)},
        )
    else:
        seller_sla = oracle_service.fetch_all(
            """
            SELECT seller_id, shop_name, seller_state, seller_status, monthly_strikes,
                   total_orders, late_handovers, total_fines
            FROM v_seller_sla_summary
            ORDER BY monthly_strikes DESC, late_handovers DESC, total_orders DESC
            FETCH FIRST 15 ROWS ONLY
            """
        )
    return delay_stats, monthly_trends, seller_sla


def _load_oracle_ml_rows(user: dict[str, Any]) -> list[dict[str, Any]]:
    """Fetch order/shipment feature rows from Oracle for ML training and risk scoring."""
    role = user['user_role']
    entity_id = user.get('entity_id')
    if role == 'SELLER' and entity_id is not None:
        where_extra = 'AND oi.seller_id = :eid'
        params: dict[str, Any] = {'eid': int(entity_id)}
    else:
        where_extra = ''
        params = {}

    return oracle_service.fetch_all(
        f"""
        SELECT
            o.order_id,
            o.order_status,
            o.purchase_timestamp,
            o.promised_delivery_date,
            sh.actual_delivery_at,
            p.weight_g,
            oi.price,
            oi.freight_value,
            s.state_code AS seller_state,
            c.state_code AS buyer_state
        FROM orders o
        JOIN customers c ON c.customer_id = o.customer_id
        JOIN order_items oi ON oi.order_id = o.order_id AND oi.item_sequence = 1
        JOIN sellers s ON s.seller_id = oi.seller_id
        JOIN products p ON p.product_id = oi.product_id
        LEFT JOIN shipments sh ON sh.order_id = o.order_id
        WHERE o.order_status <> 'CANCELLED' {where_extra}
        ORDER BY o.order_id DESC
        FETCH FIRST 5000 ROWS ONLY
        """,
        params,
    )


def load_olist_csv_sample(dataset_dir: Path | None = None, nrows: int = 4000) -> pd.DataFrame:
    """Load and join a bounded Olist CSV sample as fallback when Oracle lacks ML volume."""
    root = dataset_dir or _DATASET_DIR
    orders_path = root / 'olist_orders_dataset.csv'
    items_path = root / 'olist_order_items_dataset.csv'
    products_path = root / 'olist_products_dataset.csv'
    sellers_path = root / 'olist_sellers_dataset.csv'
    customers_path = root / 'olist_customers_dataset.csv'

    if not (orders_path.exists() and items_path.exists() and products_path.exists()):
        return pd.DataFrame()

    orders = pd.read_csv(orders_path, nrows=nrows)
    items = pd.read_csv(items_path, nrows=nrows * 2).drop_duplicates(subset=['order_id'])
    products = pd.read_csv(products_path)[['product_id', 'product_category_name', 'product_weight_g']]

    df = orders.merge(items, on='order_id', how='inner').merge(products, on='product_id', how='left')

    if sellers_path.exists():
        sellers = pd.read_csv(sellers_path)[['seller_id', 'seller_state']]
        df = df.merge(sellers, on='seller_id', how='left')
    else:
        df['seller_state'] = 'SP'

    if customers_path.exists():
        customers = pd.read_csv(customers_path)[['customer_id', 'customer_state']]
        df = df.merge(customers, on='customer_id', how='left')
    else:
        df['customer_state'] = 'SP'

    df = df.rename(
        columns={
            'order_purchase_timestamp': 'purchase_timestamp',
            'order_estimated_delivery_date': 'promised_delivery_date',
            'order_delivered_customer_date': 'actual_delivery_at',
            'product_weight_g': 'weight_g',
            'customer_state': 'buyer_state',
            'product_category_name': 'category_name',
        }
    )
    return df


def _prepare_feature_frame(raw_df: pd.DataFrame) -> pd.DataFrame:
    """Engineer numeric features and target transit_days from Oracle or CSV dataframe."""
    if raw_df.empty:
        return pd.DataFrame()

    df = raw_df.copy()
    df['purchase_dt'] = pd.to_datetime(df['purchase_timestamp'], errors='coerce')
    df['promised_dt'] = pd.to_datetime(df['promised_delivery_date'], errors='coerce')
    df['delivered_dt'] = pd.to_datetime(df['actual_delivery_at'], errors='coerce')

    df = df.dropna(subset=['purchase_dt', 'promised_dt']).copy()
    if df.empty:
        return pd.DataFrame()

    df['weight_g'] = pd.to_numeric(df['weight_g'], errors='coerce').fillna(500.0).clip(lower=1.0)
    df['price'] = pd.to_numeric(df['price'], errors='coerce').fillna(50.0).clip(lower=0.0)
    df['freight_value'] = pd.to_numeric(df['freight_value'], errors='coerce').fillna(15.0).clip(lower=0.0)
    df['same_state'] = (
        df.get('seller_state', pd.Series('XX', index=df.index)).fillna('').astype(str)
        == df.get('buyer_state', pd.Series('YY', index=df.index)).fillna('').astype(str)
    ).astype(int)
    df['promised_days'] = ((df['promised_dt'] - df['purchase_dt']).dt.total_seconds() / 86400.0).clip(lower=1.0)
    df['purchase_dow'] = df['purchase_dt'].dt.dayofweek.astype(int)
    df['purchase_month'] = df['purchase_dt'].dt.month.astype(int)
    df['actual_transit_days'] = (df['delivered_dt'] - df['purchase_dt']).dt.total_seconds() / 86400.0
    return df


def train_and_compare_models(feature_df: pd.DataFrame) -> tuple[list[dict[str, Any]], Any]:
    """Train Linear Regression and Random Forest Regressor and return metrics + best model."""
    completed = feature_df.dropna(subset=['actual_transit_days']).copy()
    completed = completed[(completed['actual_transit_days'] >= 0.0) & (completed['actual_transit_days'] <= 120.0)]

    if len(completed) < 12:
        return [], None

    X = completed[_FEATURE_COLS].astype(float)
    y = completed['actual_transit_days'].astype(float)

    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)

    candidates = [
        ('Linear Regression', LinearRegression()),
        ('Random Forest Regressor', RandomForestRegressor(n_estimators=60, max_depth=8, random_state=42, n_jobs=1)),
    ]

    results: list[dict[str, Any]] = []
    trained_models: list[tuple[str, float, Any]] = []

    for name, model in candidates:
        model.fit(X_train, y_train)
        preds = model.predict(X_test)
        mae = float(mean_absolute_error(y_test, preds))
        rmse = float(math.sqrt(mean_squared_error(y_test, preds)))
        r2 = float(r2_score(y_test, preds)) if len(y_test) > 1 and np.var(y_test) > 0 else 0.0
        results.append(
            {
                'model': name,
                'mae_days': round(mae, 2),
                'rmse_days': round(rmse, 2),
                'r2_score': round(r2, 4),
                'train_rows': int(len(X_train)),
                'test_rows': int(len(X_test)),
                'selected': 'No',
            }
        )
        trained_models.append((name, rmse, model))

    best_idx = min(range(len(trained_models)), key=lambda idx: trained_models[idx][1])
    results[best_idx]['selected'] = 'Yes'
    return results, trained_models[best_idx][2]


def _update_oracle_shipment_predictions(oracle_df: pd.DataFrame, model: Any) -> tuple[int, int]:
    """Predict transit days on open Oracle shipments and flag DELAY_RISK_WARNING."""
    if model is None or oracle_df.empty or 'order_id' not in oracle_df.columns:
        return 0, 0

    open_rows = oracle_df[
        oracle_df['actual_delivery_at'].isna()
        & (~oracle_df['order_status'].astype(str).str.upper().isin(['CANCELLED', 'DELIVERED', 'DELAYED']))
    ].copy()
    if open_rows.empty:
        return 0, 0

    preds = model.predict(open_rows[_FEATURE_COLS].astype(float))
    updated = 0
    flagged = 0
    for (_, row), pred_days in zip(open_rows.iterrows(), preds):
        pred_val = round(max(0.5, float(pred_days)), 2)
        flag = 'DELAY_RISK_WARNING' if pred_val > float(row['promised_days']) else 'NORMAL'
        count = oracle_service.execute_dml(
            """
            UPDATE shipments
            SET predicted_transit_days = :pred,
                delay_risk_flag = :flag
            WHERE order_id = :oid
            """,
            {'pred': pred_val, 'flag': flag, 'oid': int(row['order_id'])},
            commit=True,
        )
        updated += count
        if flag == 'DELAY_RISK_WARNING':
            flagged += count
    return updated, flagged


def _build_series_from_views(
    delay_stats: list[dict[str, Any]],
    monthly_trends: list[dict[str, Any]],
    seller_sla: list[dict[str, Any]],
    fallback_df: pd.DataFrame,
) -> list[dict[str, Any]]:
    series: list[dict[str, Any]] = []

    if delay_stats:
        cat_agg: dict[str, list[float]] = {}
        state_late: dict[str, int] = {}
        for r in delay_stats:
            cat = str(r.get('category_name') or 'other')
            if r.get('avg_delivery_days') is not None:
                cat_agg.setdefault(cat, []).append(float(r['avg_delivery_days']))
            st = str(r.get('buyer_state') or 'XX')
            state_late[st] = state_late.get(st, 0) + int(r.get('late_orders') or 0)

        top_cats = sorted(
            ((k, round(sum(v) / len(v), 2)) for k, v in cat_agg.items() if v),
            key=lambda kv: kv[1],
            reverse=True,
        )[:8]
        if top_cats:
            series.append(
                {
                    'name': 'Avg Delivery Days by Category',
                    'labels': [k for k, _ in top_cats],
                    'values': [v for _, v in top_cats],
                }
            )

        top_states = sorted(state_late.items(), key=lambda kv: kv[1], reverse=True)[:8]
        if top_states:
            series.append(
                {
                    'name': 'Late Orders by Buyer State',
                    'labels': [k for k, _ in top_states],
                    'values': [v for _, v in top_states],
                }
            )
    elif not fallback_df.empty and 'category_name' in fallback_df.columns:
        delivered = fallback_df.dropna(subset=['actual_transit_days'])
        if not delivered.empty:
            cat_grp = (
                delivered.groupby('category_name')['actual_transit_days']
                .mean()
                .round(2)
                .sort_values(ascending=False)
                .head(8)
            )
            series.append(
                {
                    'name': 'Avg Delivery Days by Category (CSV Sample)',
                    'labels': [str(idx) for idx in cat_grp.index],
                    'values': [float(v) for v in cat_grp.values],
                }
            )
        if 'buyer_state' in delivered.columns:
            late_mask = delivered['delivered_dt'] > delivered['promised_dt']
            st_grp = delivered[late_mask].groupby('buyer_state').size().sort_values(ascending=False).head(8)
            if not st_grp.empty:
                series.append(
                    {
                        'name': 'Late Orders by Buyer State (CSV Sample)',
                        'labels': [str(idx) for idx in st_grp.index],
                        'values': [int(v) for v in st_grp.values],
                    }
                )

    if monthly_trends:
        series.append(
            {
                'name': 'Monthly Order Volume',
                'labels': [str(r.get('order_month') or '') for r in monthly_trends],
                'values': [int(r.get('order_count') or 0) for r in monthly_trends],
            }
        )

    if seller_sla:
        top_sellers = seller_sla[:8]
        series.append(
            {
                'name': 'Seller Monthly SLA Strikes',
                'labels': [str(r.get('shop_name') or f"Seller #{r.get('seller_id')}") for r in top_sellers],
                'values': [int(r.get('monthly_strikes') or 0) for r in top_sellers],
            }
        )

    return series


def get_analytics(user: dict[str, Any]) -> dict[str, Any]:
    """Compute Oracle + ML analytics payload for GET /api/analytics."""
    delay_stats, monthly_trends, seller_sla = _load_oracle_analytics_views(user)
    oracle_raw = pd.DataFrame(_load_oracle_ml_rows(user))
    oracle_features = _prepare_feature_frame(oracle_raw)

    completed_oracle = (
        oracle_features.dropna(subset=['actual_transit_days']) if not oracle_features.empty else pd.DataFrame()
    )

    csv_features = pd.DataFrame()
    data_source = 'oracle'
    if len(completed_oracle) >= 12:
        train_df = oracle_features
    else:
        csv_raw = load_olist_csv_sample()
        csv_features = _prepare_feature_frame(csv_raw)
        if not csv_features.empty:
            train_df = csv_features
            data_source = 'oracle+olist_csv_fallback'
        else:
            train_df = oracle_features

    models, best_model = train_and_compare_models(train_df)
    updated_shipments, flagged_warnings = _update_oracle_shipment_predictions(oracle_features, best_model)

    series = _build_series_from_views(delay_stats, monthly_trends, seller_sla, csv_features)

    findings: list[str] = []
    if series:
        first_s = series[0]
        if first_s['labels'] and first_s['values']:
            findings.append(
                f"Highest average delivery duration in '{first_s['name']}': "
                f"{first_s['labels'][0]} ({first_s['values'][0]} days)."
            )
    if models:
        winner = next((m for m in models if m['selected'] == 'Yes'), models[0])
        findings.append(
            f"Best transit-day prediction model: {winner['model']} "
            f"(RMSE={winner['rmse_days']} days, MAE={winner['mae_days']} days, R2={winner['r2_score']})."
        )
    if updated_shipments > 0:
        findings.append(
            f"Scored {updated_shipments} open Oracle shipment(s); "
            f"flagged {flagged_warnings} shipment(s) with DELAY_RISK_WARNING."
        )
    if seller_sla:
        suspended_cnt = sum(1 for s in seller_sla if str(s.get('seller_status') or '').upper() == 'SUSPENDED')
        findings.append(f"Active SLA summary covers {len(seller_sla)} seller(s), with {suspended_cnt} suspended.")
    if not findings:
        findings.append('Insufficient completed shipment history in Oracle or CSV dataset to compute findings.')

    return {
        'ok': True,
        'data_source': data_source,
        'series': series,
        'findings': findings,
        'models': models,
        'metrics': models,
        'updated_shipments': updated_shipments,
        'flagged_warnings': flagged_warnings,
    }
