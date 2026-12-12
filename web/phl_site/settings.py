# =============================================================
# settings.py
# Django settings. The website keeps NO data of its own: every
# record lives in Oracle and is reached through our PL/SQL
# packages (see portal/oracle.py). So there is no Django
# database; the login is kept in a signed browser cookie.
# =============================================================

import os
import sys
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent      # the web folder
ROOT = BASE_DIR.parent                                 # the project folder
sys.path.insert(0, str(ROOT))                          # finds db.py
sys.path.insert(0, str(ROOT / "chatbot"))              # finds chatbot.py

import db                                              # noqa: E402,F401  reads .env

# Secret used to sign the login cookie: from .env, never in code
SECRET_KEY = os.getenv("DJANGO_SECRET_KEY")
if not SECRET_KEY:
    raise RuntimeError("Missing in .env: DJANGO_SECRET_KEY")

DEBUG = True                          # a local demo, not a public server
ALLOWED_HOSTS = ["localhost", "127.0.0.1"]

INSTALLED_APPS = [
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "portal",                          # our pages
]

MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",         # protects every form
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]

ROOT_URLCONF = "phl_site.urls"
WSGI_APPLICATION = "phl_site.wsgi.application"

TEMPLATES = [{
    "BACKEND": "django.template.backends.django.DjangoTemplates",
    "DIRS": [],
    "APP_DIRS": True,
    "OPTIONS": {"context_processors": [
        "django.template.context_processors.request",
        "django.contrib.messages.context_processors.messages",
    ]},
}]

DATABASES = {}                                         # all data is in Oracle
SESSION_ENGINE = "django.contrib.sessions.backends.signed_cookies"
SESSION_COOKIE_HTTPONLY = True
SESSION_EXPIRE_AT_BROWSER_CLOSE = True
MESSAGE_STORAGE = "django.contrib.messages.storage.cookie.CookieStorage"

STATIC_URL = "static/"
LANGUAGE_CODE = "en-us"
TIME_ZONE = "Africa/Kigali"
USE_TZ = True
