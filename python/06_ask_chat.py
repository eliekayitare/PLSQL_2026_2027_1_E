
import ask_engine as ai

print("ASK ENGINE FILE:", ai.__file__)

connection, cursor = ai.open_ai_connection()

try:
    schema_text, allowed_views = ai.read_schema(cursor)

    cursor.execute("SELECT USER FROM dual")
    print("Connected as", cursor.fetchone()[0], "| model:", ai.model_name())
    print("Views the AI may read:", ", ".join(allowed_views))
    print("Ask a question in normal words. Type exit to stop.\n")

    while True:
        question = input("You: ").strip()

        if question.lower() in ("exit", "quit", ""):
            break

        result = ai.ask(question, cursor, schema_text, allowed_views)

        print("\nSystem:", result["answer"])

        if result["sql"]:
            print("   (SQL run: " + result["sql"] + ")")
            print("   (source: " + ", ".join(result["sources"]) + ")")

        print()

finally:
    cursor.close()
    connection.close()
    print("Bye.")
