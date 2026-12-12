import os
from dotenv import load_dotenv
from urllib.parse import urlparse

load_dotenv()

def oracle_config():
    required = ("ORACLE_USER", "ORACLE_PASSWORD", "ORACLE_DSN")
    missing = [name for name in required if not os.getenv(name)]
    if missing:
        raise RuntimeError(
            "Missing environment variables: " + ", ".join(missing)
        )
    return {
        "user": os.environ["ORACLE_USER"],
        "password": os.environ["ORACLE_PASSWORD"],
        "dsn": os.environ["ORACLE_DSN"],
    }


def ai_oracle_config():
    required = ("AI_ORACLE_USER", "AI_ORACLE_PASSWORD", "AI_ORACLE_DSN")
    missing = [name for name in required if not os.getenv(name)]
    if missing:
        raise RuntimeError(
            "Missing environment variables: " + ", ".join(missing)
        )
    return {
        "user": os.environ["AI_ORACLE_USER"],
        "password": os.environ["AI_ORACLE_PASSWORD"],
        "dsn": os.environ["AI_ORACLE_DSN"],
    }


def web_oracle_config():
    required = ("WEB_ORACLE_USER", "WEB_ORACLE_PASSWORD", "WEB_ORACLE_DSN")
    missing = [name for name in required if not os.getenv(name)]
    if missing:
        raise RuntimeError(
            "Missing environment variables: " + ", ".join(missing)
        )
    return {
        "user": os.environ["WEB_ORACLE_USER"],
        "password": os.environ["WEB_ORACLE_PASSWORD"],
        "dsn": os.environ["WEB_ORACLE_DSN"],
    }


def ollama_config():
    base_url = os.getenv("OLLAMA_BASE_URL", "http://127.0.0.1:11434").rstrip("/")
    parsed_url = urlparse(base_url)
    if parsed_url.scheme != "http" or parsed_url.hostname not in {
        "localhost", "127.0.0.1", "::1",
    } or parsed_url.port != 11434:
        raise RuntimeError(
            "OLLAMA_BASE_URL must use local HTTP on loopback port 11434."
        )
    return {
        "base_url": base_url,
        "model": os.getenv("OLLAMA_MODEL", "llama3.2:3b"),
    }
