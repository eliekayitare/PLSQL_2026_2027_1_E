"""Django settings for the Delivery Delay & Seller Penalty backend API."""
from __future__ import annotations

import os
from pathlib import Path

from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent.parent
load_dotenv(BASE_DIR / '.env')


def _split_csv(value: str, default: list[str]) -> list[str]:
    items = [item.strip() for item in value.split(',') if item.strip()]
    return items or default


SECRET_KEY = os.getenv('DJANGO_SECRET_KEY', 'dev-only-insecure-key-change-in-env')
DEBUG = os.getenv('DJANGO_DEBUG', 'True').lower() in ('1', 'true', 'yes', 'on')

ALLOWED_HOSTS = _split_csv(
    os.getenv('DJANGO_ALLOWED_HOSTS', 'localhost,127.0.0.1'),
    ['localhost', '127.0.0.1'],
)

INSTALLED_APPS = [
    'django.contrib.contenttypes',
    'django.contrib.staticfiles',
    'corsheaders',
    'api',
]

MIDDLEWARE = [
    'corsheaders.middleware.CorsMiddleware',
    'django.middleware.security.SecurityMiddleware',
    'django.middleware.common.CommonMiddleware',
]

ROOT_URLCONF = 'config.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.request',
            ],
        },
    },
]

WSGI_APPLICATION = 'config.wsgi.application'
ASGI_APPLICATION = 'config.asgi.application'

# Oracle is accessed directly in Thin Mode via oracledb (no Django ORM tables required).
DATABASES: dict[str, dict[str, str]] = {}

LANGUAGE_CODE = 'en-us'
TIME_ZONE = 'UTC'
USE_I18N = False
USE_TZ = True

STATIC_URL = 'static/'
DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'

CORS_ALLOWED_ORIGINS = _split_csv(
    os.getenv('CORS_ALLOWED_ORIGINS', 'http://localhost:5173,http://127.0.0.1:5173'),
    ['http://localhost:5173', 'http://127.0.0.1:5173'],
)
CORS_ALLOW_HEADERS = [
    'accept',
    'authorization',
    'content-type',
    'origin',
    'x-requested-with',
]

ORACLE_CONFIG = {
    'user': os.getenv('ORACLE_USER', ''),
    'password': os.getenv('ORACLE_PASSWORD', ''),
    'dsn': os.getenv('ORACLE_DSN', 'localhost:1521/FREEPDB1'),
}

AUTH_TOKEN_TTL_SECONDS = int(os.getenv('AUTH_TOKEN_TTL_SECONDS', '43200'))

AI_LLM_CONFIG = {
    'base_url': os.getenv('AI_LLM_BASE_URL', '').strip(),
    'model': os.getenv('AI_LLM_MODEL', 'qwen2.5-coder:7b').strip(),
    'api_key': os.getenv('AI_LLM_API_KEY', '').strip(),
    'timeout_seconds': int(os.getenv('AI_LLM_TIMEOUT_SECONDS', '15')),
}
