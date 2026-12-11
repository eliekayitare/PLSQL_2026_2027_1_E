from django.urls import path

from . import api, views

urlpatterns = [
    path("api/v1/session/", api.session, name="api_session"),
    path("api/v1/login/", api.login, name="api_login"),
    path("api/v1/logout/", api.logout, name="api_logout"),
    path("api/v1/dashboard/", api.dashboard, name="api_dashboard"),
    path("api/v1/analytics/", api.analytics, name="api_analytics"),
    path("api/v1/markets/", api.markets, name="api_markets"),
    path("api/v1/farmer/harvests/", api.farmer_harvests, name="api_farmer_harvests"),
    path(
        "api/v1/farmer/sales/",
        api.record_harvest_sale,
        name="api_record_harvest_sale",
    ),
    path("api/v1/farmer/loans/", api.farmer_loans, name="api_farmer_loans"),
    path("api/v1/officer/queue/", api.officer_queue, name="api_officer_queue"),
    path(
        "api/v1/officer/loans/<int:loan_id>/review/",
        api.review_loan,
        name="api_review_loan",
    ),
    path(
        "api/v1/admin/loans/<int:loan_id>/disburse/",
        api.disburse_loan,
        name="api_disburse_loan",
    ),
    path(
        "api/v1/officer/harvests/<int:harvest_id>/verify/",
        api.verify_harvest,
        name="api_verify_harvest",
    ),
    path("api/v1/repayments/", api.record_repayment, name="api_record_repayment"),
    path(
        "api/v1/repayment-options/",
        api.repayment_options,
        name="api_repayment_options",
    ),
    path(
        "api/v1/admin/approved-loans/",
        api.approved_loans,
        name="api_approved_loans",
    ),
    path("api/v1/admin/users/", api.admin_users, name="api_admin_users"),
    path(
        "api/v1/admin/farmers/",
        api.admin_create_farmer,
        name="api_admin_create_farmer",
    ),
    path(
        "api/v1/admin/seasons/",
        api.admin_create_season,
        name="api_admin_create_season",
    ),
    path(
        "api/v1/admin/seasons/<str:season_code>/",
        api.admin_rename_season,
        name="api_admin_rename_season",
    ),
    path(
        "api/v1/admin/price-policies/",
        api.admin_set_price_policy,
        name="api_admin_set_price_policy",
    ),
    path(
        "api/v1/admin/credit-risk-policy/",
        api.admin_set_credit_risk_policy,
        name="api_admin_set_credit_risk_policy",
    ),
    path(
        "api/v1/admin/users/<int:app_user_id>/",
        api.admin_update_user,
        name="api_admin_update_user",
    ),
    path(
        "api/v1/assistant/",
        api.assistant_chat,
        name="api_assistant",
    ),
    path(
        "api/v1/reports/<slug:report_name>.csv",
        api.report_download,
        name="api_report_download",
    ),
    path("dashboard/", views.dashboard, name="dashboard"),
    path("farmer/loans/apply/", views.loan_application, name="loan_application"),
    path("farmer/harvests/new/", views.harvest_create, name="harvest_create"),
    path("farmer/markets/", views.market_prices, name="market_prices"),
    path("farmer/forecasts/", views.forecasts, name="forecasts"),
    path("analytics/", views.analytics, name="analytics"),
    path("assistant/", views.assistant_chat, name="assistant"),
    path("reports/", views.reports, name="reports"),
    path(
        "reports/<slug:report_name>.csv",
        views.download_report,
        name="download_report",
    ),
    path("officer/dashboard/", views.officer_dashboard, name="officer_dashboard"),
    path("admin/dashboard/", views.admin_dashboard, name="admin_dashboard"),
]
