import sys
from pathlib import Path
from importlib import import_module

from . import services


class AssistantUnavailable(RuntimeError):
    pass


def answer(question, principal, connection):
    project_root = Path(__file__).resolve().parents[2]
    root_text = str(project_root)
    if root_text not in sys.path:
        sys.path.insert(0, root_text)

    try:
        chatbot = import_module("Big_data.ai_assistant.ai_chatbot")
    except ImportError as error:
        raise AssistantUnavailable(
            "The AgriFin AI dependencies are not installed in the webapp environment."
        ) from error

    roles = set(principal["roles"])
    if roles.intersection({"SYSTEM_ADMIN", "MARKET_OFFICER"}):
        return chatbot.answer_question(question)
    if "FARMER" not in roles or principal.get("farmer_id") is None:
        raise AssistantUnavailable("No supported AgriFin role is assigned.")

    context = services.fetch_farmer_assistant_context(connection, principal)
    return chatbot.answer_farmer_question(question, context)
