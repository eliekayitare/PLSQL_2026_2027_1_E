"""Interactive read-only Oracle assistant for the conflict monitoring project.

Questions and result rows are sent to Groq. Results and explanations can be wrong.
"""
import getpass
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
for directory in (ROOT / 'oracle_driver', ROOT / 'groq_sdk'):
    if directory.is_dir():
        sys.path.insert(0, str(directory))


def main():
    from dotenv import load_dotenv
    import oracledb
    import flexible_assistant as assistant

    load_dotenv(ROOT / '.env', override=False)
    api_key = os.getenv('GROQ_API_KEY') or getpass.getpass('Groq API key: ')
    if not api_key.strip():
        print('A Groq API key is required.')
        return 1
    password = os.getenv('ORACLE_READ_PASSWORD') or getpass.getpass('CONFLICT_AI_READ password: ')
    print('Connecting to Oracle...')
    try:
        with oracledb.connect(user='CONFLICT_AI_READ', password=password, dsn='localhost:1521/XEPDB1') as connection:
            password = None
            print('Connected. Ask a question about the conflict data, or type quit to exit.')
            print('Questions and relevant results are sent to Groq. Type /details for evidence or /reset to start a new conversation.')
            last_result = None
            history = []
            while True:
                try:
                    question = input('\nQuestion: ').strip()
                except EOFError:
                    break
                if question.lower() in ('quit', 'exit'):
                    break
                if not question:
                    continue
                if question.lower() == '/reset':
                    history.clear()
                    last_result = None
                    print('Conversation cleared.')
                    continue
                if question.lower() == '/details':
                    if last_result:
                        sql, columns, rows, truncated = last_result
                        print('\nQuery: ' + sql + '\n' + ' | '.join(columns))
                        for row in rows:
                            print(' | '.join(str(value) for value in row))
                        if truncated:
                            print('Only the first 50 rows are shown.')
                    else:
                        print('No generated query available yet.')
                    continue
                try:
                    last_result = None
                    resolved = assistant.resolve_follow_up(question, history, api_key)
                    if resolved['clarification']:
                        history.append(question)
                        history = history[-4:]
                        print('\n' + resolved['clarification'])
                        continue
                    question_for_data = resolved['question']
                    sql = assistant.generate_sql(question_for_data, api_key)
                    columns, rows, truncated = assistant.run_query(connection, sql)
                    last_result = (sql, columns, rows, truncated)
                    if not rows:
                        print('\nAnswer: No matching records were found in the available data.')
                    else:
                        print('\nAnswer: ' + assistant.explain(question_for_data, columns, rows, truncated, api_key, sql=sql))
                    if truncated:
                        print('Only the first 50 rows were returned; narrow the question for a complete result.')
                    history.append(question_for_data)
                    history = history[-4:]

                except ValueError as error:
                    print('Cannot answer:', str(error))
                except oracledb.Error:
                    print('Database query failed. Check the view permissions and query.')
                except Exception as error:
                    print('Request failed:', type(error).__name__, '(check connection, key, or model).')
    except oracledb.Error:
        print('Oracle connection failed. Check Oracle is running and the read-only password.')
        return 1
    finally:
        password = api_key = None
    print('Connection closed.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
