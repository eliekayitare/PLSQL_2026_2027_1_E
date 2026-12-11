"""Bounded local Ollama communication with optional background preloading."""

import os
import time
from threading import Lock, Thread

import requests

from config import (
    ollama_cold_timeout_seconds,
    ollama_context_size,
    ollama_keep_alive,
    ollama_max_tokens,
    ollama_preload_enabled,
    ollama_retry_cooldown_seconds,
    ollama_settings,
    ollama_temperature,
    ollama_warm_timeout_seconds,
)

_unavailable_until = 0.0
_request_lock = Lock()
_state_lock = Lock()
_session = requests.Session()
_state = "loading"
_last_error = None
_preload_started = False
_model_ready_at = 0.0


def _set_state(state: str, error: str | None = None) -> None:
    global _state, _last_error
    with _state_lock:
        _state = state
        _last_error = error


def _endpoint(path: str) -> str:
    return ollama_settings()["url"].rstrip("/") + path


def _model_is_loaded() -> bool:
    """Use Ollama's process list without loading a model or exposing details."""
    try:
        response = _session.get(_endpoint("/api/ps"), timeout=5)
        response.raise_for_status()
        models = response.json().get("models", [])
        wanted = ollama_settings()["model"]
        return any(item.get("name") == wanted or item.get("model") == wanted for item in models if isinstance(item, dict))
    except (requests.RequestException, ValueError, AttributeError):
        return False


def status() -> dict[str, str | bool]:
    """Return a safe UI status; never expose raw local service errors."""
    with _state_lock:
        current, error = _state, _last_error
    if current == "unavailable" and time.monotonic() >= _unavailable_until:
        with _state_lock:
            global _preload_started
            _preload_started = False
        start_preload()
        current, error = "loading", None
    elif current != "ready" and _model_is_loaded():
        _set_state("ready")
        current, error = "ready", None
    return {"state": current, "available": current == "ready", "model": ollama_settings()["model"], "error": error or ""}


def _preload() -> None:
    global _model_ready_at, _unavailable_until
    _set_state("loading")
    try:
        with _request_lock:
            response = _session.post(
                _endpoint("/api/generate"),
                json={
                    "model": ollama_settings()["model"],
                    "prompt": "Reply with READY only.",
                    "stream": False,
                    "keep_alive": ollama_keep_alive(),
                    "options": {"temperature": ollama_temperature(), "num_ctx": ollama_context_size(), "num_predict": 8},
                },
                timeout=ollama_cold_timeout_seconds(),
            )
        response.raise_for_status()
        body = response.json()
        if not isinstance(body.get("response"), str):
            raise ValueError("empty preload response")
        _model_ready_at = time.monotonic()
        _set_state("ready")
    except (requests.Timeout, requests.RequestException, ValueError):
        _unavailable_until = time.monotonic() + ollama_retry_cooldown_seconds()
        _set_state("unavailable", "The local model is not ready. Deterministic answers remain available.")


def start_preload() -> None:
    """Start at most one daemon preload, avoiding the Werkzeug parent process."""
    global _preload_started
    if not ollama_preload_enabled() or os.environ.get("WERKZEUG_RUN_MAIN") == "false":
        return
    with _state_lock:
        if _preload_started:
            return
        _preload_started = True
    Thread(target=_preload, name="ollama-preload", daemon=True).start()


def generate(prompt: str) -> tuple[str | None, str | None, dict]:
    global _unavailable_until, _model_ready_at
    if time.monotonic() < _unavailable_until:
        return None, "The local Ollama service is temporarily unavailable after a recent timeout.", {}
    settings = ollama_settings()
    loaded = _model_is_loaded() or (time.monotonic() - _model_ready_at < 600)
    timeout = ollama_warm_timeout_seconds() if loaded else ollama_cold_timeout_seconds()
    try:
        with _request_lock:
            response = _session.post(
                _endpoint("/api/generate"),
                json={"model": settings["model"], "prompt": prompt, "stream": False, "keep_alive": ollama_keep_alive(),
                      "options": {"temperature": ollama_temperature(), "num_ctx": ollama_context_size(), "num_predict": ollama_max_tokens()}},
                timeout=timeout,
            )
        response.raise_for_status()
        body = response.json()
        answer = body.get("response")
        telemetry = {
            "timeout_seconds": timeout,
            "loaded_before_request": loaded,
            "total_duration_ns": body.get("total_duration"),
            "done": body.get("done"),
            "done_reason": body.get("done_reason"),
            "prompt_eval_count": body.get("prompt_eval_count"),
            "eval_count": body.get("eval_count"),
            "max_tokens": settings.get("max_tokens", ollama_max_tokens()),
        }
        if not isinstance(answer, str) or not answer.strip():
            return None, "Ollama returned an empty response.", body
        if body.get("done_reason") in {"length", "max_tokens"}:
            return None, "Ollama reached its output limit before completing the answer.", telemetry
        _model_ready_at = time.monotonic()
        _set_state("ready")
        return answer.strip(), None, telemetry
    except requests.Timeout:
        _unavailable_until = time.monotonic() + ollama_retry_cooldown_seconds()
        _set_state("unavailable", "The local Ollama request timed out. Deterministic answers remain available.")
        return None, "The local Ollama request timed out.", {}
    except (requests.RequestException, ValueError):
        _unavailable_until = time.monotonic() + ollama_retry_cooldown_seconds()
        _set_state("unavailable", "The local Ollama service is unavailable. Deterministic answers remain available.")
        return None, "The local Ollama service is unavailable.", {}
