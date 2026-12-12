"""All addresses of the website are in portal/urls.py."""
from django.urls import include, path

urlpatterns = [path("", include("portal.urls"))]
