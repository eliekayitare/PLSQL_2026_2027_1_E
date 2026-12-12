# =============================================================
# chatbot.py
# "Ask the system": answers simple questions about loss in
# plain words. It reads ONLY the v_ai_* views (totals, no
# farmer details) as the read-only user phl_ai_reader, so it
# can never change data. If the views cannot answer, it says
# so instead of inventing an answer.
# Try it:  python chatbot/chatbot.py
# =============================================================

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import db                                   # noqa: E402

# topic -> (words that point to it, view, name column)
TOPICS = {
    "stage":    (["stage", "stages", "cause", "causes", "why"], "v_ai_stage", "stage"),
    "category": (["category", "categories"], "v_ai_category", "category_name"),
    "district": (["district", "districts"], "v_ai_district", "district_name"),
    "province": (["province", "provinces"], "v_ai_province", "province_name"),
    "crop":     (["crop", "crops"], "v_ai_crop", "crop_name"),
    "overview": (["total", "overall", "how much", "summary"], "v_ai_overview", None),
}
NO_RICE_WORDS = ["without rice", "without paddy", "excluding rice", "no rice"]
UNSAFE_WORDS = ["delete", "drop", "update", "insert", "password", "farmer name"]
# The views hold one past season: no future, no awards, no prices
OUT_OF_SCOPE_WORDS = ["will", "next year", "tomorrow", "future", "forecast",
                      "award", "win", "price", "prices", "weather"]
NO_DATA = ("I don't have that data. I can only answer from the loss views: "
           "total loss, crops, crop categories, districts, provinces and "
           "the stages where food is lost.")

KNOWN_NAMES = {}                            # filled the first time


def has_word(text, word):
    """True if the word or phrase is in the text as whole words."""
    return " " + word + " " in " " + text + " "


def load_names(connection):
    """Read the real district, province and crop names once."""
    for topic in ["district", "province", "crop"]:
        view, column = TOPICS[topic][1], TOPICS[topic][2]
        table = db.query(connection, "SELECT DISTINCT " + column
                         + " FROM " + db.OWNER + "." + view)
        KNOWN_NAMES[topic] = list(table[column])


def find_name(text):
    """A known name in the question, e.g. ('district', 'Nyagatare')."""
    for topic in KNOWN_NAMES:
        for name in KNOWN_NAMES[topic]:
            if has_word(text, name.lower()):
                return topic, name
    return None, None


def find_topic(text):
    for topic in TOPICS:
        for word in TOPICS[topic][0]:
            if has_word(text, word):
                return topic
    return None


def kg(value):
    return f"{value:,.0f} kg"


def describe(topic, scope, name, table):
    """Plain sentences built only from the rows we got."""
    if table.empty:
        return NO_DATA
    if topic == "overview":
        row = table.iloc[0]
        return (f"{scope}: {kg(row['total_loss_kg'])} were lost after harvest, "
                f"{row['loss_pct_of_harvest']}% of the harvest. "
                f"{row['records_with_loss']:,} of {row['records']:,} "
                f"farmer-crop records ({row['pct_records_with_loss']}%) reported a loss.")
    label = TOPICS[topic][2]
    if name is not None:
        row = table.iloc[0]
        return (f"{name} ({scope}): {kg(row['loss_kg'])} lost, "
                f"{row['loss_pct_of_harvest']}% of its harvest and "
                f"{row['share_pct']}% of all loss.")
    lines = []
    for position, row in enumerate(table.itertuples(), start=1):  # 1, 2, 3 ...
        lines.append(f"{position}. {getattr(row, label)} - {kg(row.loss_kg)}")
    text = f"Most loss by {topic} ({scope}):\n" + "\n".join(lines)
    if topic == "stage":
        text += "\nHarvesting happens in the field and is not in the total."
    return text


def answer(connection, question):
    """The chatbot's reply to one question (always a string)."""
    text = " ".join(question.lower().replace("?", " ").split())
    if text == "":
        return "Please type a question."
    for word in UNSAFE_WORDS:
        if has_word(text, word):
            return "I can only read loss totals. I cannot change data or show people."
    for word in OUT_OF_SCOPE_WORDS:
        if has_word(text, word):
            return NO_DATA
    if not KNOWN_NAMES:
        load_names(connection)

    scope = "All crops"
    for words in NO_RICE_WORDS:
        if words in text:
            scope = "Without paddy rice"
            text = text.replace(words, " ")     # 'rice' is not a crop name here

    topic = find_topic(text)
    name_topic, name = find_name(text)
    if name is not None:
        topic = name_topic
    if topic is None:
        return NO_DATA

    view, column = TOPICS[topic][1], TOPICS[topic][2]
    sql = "SELECT * FROM " + db.OWNER + "." + view + " WHERE scope = :scope"
    binds = {"scope": scope}
    if name is not None:
        sql += " AND " + column + " = :name"   # the user's words go in as a bind
        binds["name"] = name
    if topic == "stage":
        sql += " ORDER BY loss_kg DESC"          # all 6 stages
    elif topic != "overview":
        sql += " ORDER BY loss_kg DESC FETCH FIRST 5 ROWS ONLY"
    return describe(topic, scope, name, db.query(connection, sql, binds))


if __name__ == "__main__":
    connection = db.connect("ai")
    print("Ask about post-harvest loss (type exit to stop).")
    while True:
        question = input("\nYou: ")
        if question.strip().lower() in ("exit", "quit"):
            break
        print("Bot:", answer(connection, question))
    connection.close()
