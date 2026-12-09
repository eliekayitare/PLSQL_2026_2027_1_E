"""API URL routing."""
from django.urls import path

from api import views

urlpatterns = [
    path('health', views.health_view, name='api-health'),
]
