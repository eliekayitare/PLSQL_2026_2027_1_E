"""Application configuration loaded from environment variables."""

import os
from pathlib import Path

from dotenv import load_dotenv

BACKEND_DIR = Path(__file__).resolve().parent
load_dotenv(BACKEND_DIR / ".env")


def setting(name: str, default: str = "") -> str:
    return os.getenv(name, default)


def main_database_settings() -> dict[str, str]:
    return {"user": setting("ORACLE_USER"), "password": setting("ORACLE_PASSWORD"), "dsn": setting("ORACLE_DSN", "localhost:1521/XEPDB1")}


def ai_database_settings() -> dict[str, str]:
    return {"user": setting("AI_ORACLE_USER"), "password": setting("AI_ORACLE_PASSWORD"), "dsn": setting("AI_ORACLE_DSN", "localhost:1521/XEPDB1")}


def flask_secret_key() -> str:
    return setting("FLASK_SECRET_KEY", "development-only-change-me")


def cookie_secure() -> bool:
    return setting("COOKIE_SECURE", "false").lower() == "true"


def allowed_origin() -> str:
    return setting("ALLOWED_ORIGIN", "http://localhost:5173")


def login_rate_limit() -> int:
    try:
        return max(1, int(setting("LOGIN_RATE_LIMIT", "5")))
    except ValueError:
        return 5


def login_rate_window_seconds() -> int:
    try:
        return max(10, int(setting("LOGIN_RATE_WINDOW_SECONDS", "300")))
    except ValueError:
        return 300


def session_hours() -> int:
    return 8


def ollama_settings() -> dict[str, str]:
    return {"url": setting("OLLAMA_URL", "http://localhost:11434"), "model": setting("OLLAMA_MODEL", "qwen2.5:1.5b")}


def ai_question_max_length() -> int:
    try:
        return max(100, min(2000, int(setting("AI_QUESTION_MAX_LENGTH", "500"))))
    except ValueError:
        return 500


def ai_rate_limit() -> int:
    try:
        return max(1, int(setting("AI_RATE_LIMIT", "20")))
    except ValueError:
        return 20


def ai_rate_window_seconds() -> int:
    try:
        return max(10, int(setting("AI_RATE_WINDOW_SECONDS", "300")))
    except ValueError:
        return 300


def ai_request_timeout_seconds() -> int:
    try:
        return max(5, min(120, int(setting("AI_REQUEST_TIMEOUT_SECONDS", "45"))))
    except ValueError:
        return 45


def ollama_cold_timeout_seconds() -> int:
    try:
        return max(30, min(300, int(setting("OLLAMA_COLD_TIMEOUT_SECONDS", "150"))))
    except ValueError:
        return 150


def ollama_warm_timeout_seconds() -> int:
    try:
        return max(5, min(120, int(setting("OLLAMA_WARM_TIMEOUT_SECONDS", "30"))))
    except ValueError:
        return 30


def ollama_temperature() -> float:
    try:
        return max(0.0, min(1.0, float(setting("OLLAMA_TEMPERATURE", "0.1"))))
    except ValueError:
        return 0.1


def ollama_preload_enabled() -> bool:
    return setting("OLLAMA_PRELOAD_ENABLED", "true").lower() == "true"


def ollama_retry_cooldown_seconds() -> int:
    try:
        return max(0, min(300, int(setting("OLLAMA_RETRY_COOLDOWN_SECONDS", "30"))))
    except ValueError:
        return 30


def ollama_keep_alive() -> str:
    return setting("OLLAMA_KEEP_ALIVE", "10m")


def ollama_context_size() -> int:
    try:
        return max(512, min(8192, int(setting("OLLAMA_CONTEXT_SIZE", "2048"))))
    except ValueError:
        return 2048


def ollama_max_tokens() -> int:
    try:
        return max(32, min(256, int(setting("OLLAMA_MAX_TOKENS", "128"))))
    except ValueError:
        return 128
