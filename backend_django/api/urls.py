"""API URL routing."""
from django.urls import path

from api import views

urlpatterns = [
    path('health', views.health_view, name='api-health'),
    path('auth/login', views.auth_login_view, name='api-auth-login'),
    path('auth/logout', views.auth_logout_view, name='api-auth-logout'),
    path('auth/me', views.auth_me_view, name='api-auth-me'),
    path('overview', views.overview_view, name='api-overview'),
    path('orders', views.orders_list_view, name='api-orders'),
    path('sla-ledger', views.sla_ledger_view, name='api-sla-ledger'),
    path('etl/rejections', views.etl_rejections_view, name='api-etl-rejections'),
    path('audit-history', views.audit_history_view, name='api-audit-history'),
]
