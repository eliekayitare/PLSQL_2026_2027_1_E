"""The website's addresses: one per page or action."""
from django.urls import path

from . import views

urlpatterns = [
    path("", views.login_view, name="login"),
    path("logout/", views.logout_view, name="logout"),
    path("dashboard/", views.dashboard, name="dashboard"),
    path("harvest/", views.add_harvest, name="add_harvest"),
    path("records/", views.records, name="records"),
    path("survey/", views.survey, name="survey"),
    path("alerts/", views.alerts, name="alerts"),
    path("reports/", views.reports, name="reports"),
    path("reference/", views.reference, name="reference"),
    path("users/", views.users, name="users"),
    path("ask/", views.ask_page, name="ask"),
    path("ask/answer/", views.ask_answer, name="ask_answer"),    # used by app.js
]
