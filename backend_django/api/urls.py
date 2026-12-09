"""API URL routing."""
from django.urls import path

from api import views

urlpatterns = [
    path('health', views.health_view, name='api-health'),
    path('auth/login', views.auth_login_view, name='api-auth-login'),
    path('auth/logout', views.auth_logout_view, name='api-auth-logout'),
    path('auth/me', views.auth_me_view, name='api-auth-me'),
]
