import sys
import json
import unittest
from pathlib import Path
from unittest.mock import patch
from types import SimpleNamespace
ROOT = Path(__file__).resolve().parent
sys.path[:0] = [str(ROOT / 'groq_sdk'), str(ROOT)]
import flexible_assistant as assistant

class Tests(unittest.TestCase):
    def test_view_validation(self):
        sql = 'SELECT country_name, event_count FROM v_country_year WHERE event_year = 2020'
        self.assertIn('CONFLICT_MONITOR.V_COUNTRY_YEAR', assistant.validate_sql(sql))
        # A literal before FROM must not shift the replacement position.
        sql = "SELECT 'a longer label', country_name FROM v_country_year"
        self.assertEqual(assistant.validate_sql(sql), "SELECT 'a longer label', country_name FROM CONFLICT_MONITOR.V_COUNTRY_YEAR")
        for invalid in ('DELETE FROM conflict_monitor.v_country_year',
                        'SELECT * FROM conflict_monitor.incidents',
                        'SELECT * FROM conflict_monitor.v_country_year; DROP TABLE x',
                        'SELECT * FROM conflict_monitor.v_country_year a, conflict_monitor.incidents b',
                        'SELECT dbms_lock.sleep(1) FROM conflict_monitor.v_country_year',
                        'SELECT * FROM conflict_monitor.v_country_year -- comment',
                        'SELECT * FROM conflict_monitor.v_country_year CROSS APPLY all_users',
                        'SELECT * FROM conflict_monitor.v_country_year a CROSS APPLY all_users b',
                        'SELECT * FROM conflict_monitor.v_country_year a, all_users b'):
            with self.subTest(sql=invalid), self.assertRaises(ValueError):
                assistant.validate_sql(invalid)

    def fake_client(self, content):
        response = SimpleNamespace(choices=[SimpleNamespace(message=SimpleNamespace(content=content))])
        return SimpleNamespace(chat=SimpleNamespace(completions=SimpleNamespace(create=lambda **kwargs: response)))

    def test_questions_follow_same_model_workflow(self):
        for question in ('What was recorded in Somalia?', 'Which parties were involved?', 'What day had the most fatalities?'):
            with self.subTest(question=question), patch.object(assistant, 'client_for', return_value=self.fake_client('SELECT COUNT(*) FROM v_incident_details')):
                self.assertEqual(assistant.generate_sql(question, 'test'), 'SELECT COUNT(*) FROM CONFLICT_MONITOR.V_INCIDENT_DETAILS')

    def test_model_must_not_bypass_validation(self):
        with patch.object(assistant, 'client_for', return_value=self.fake_client('DELETE FROM conflict_monitor.incidents')):
            with self.assertRaises(ValueError): assistant.generate_sql('question', 'test')

    def test_clarification_is_not_executed_as_sql(self):
        with patch.object(assistant, 'client_for', return_value=self.fake_client('CLARIFY: Which years?')):
            with self.assertRaisesRegex(ValueError, 'Which years'): assistant.generate_sql('question', 'test')

    def test_context_and_clarification(self):
        result = json.dumps({'question': 'Which parties were recorded in Somalia in 2000?', 'clarification': None})
        with patch.object(assistant, 'client_for', return_value=self.fake_client(result)):
            self.assertIn('Somalia', assistant.resolve_follow_up('Which parties?', ['Somalia in 2000'], 'test')['question'])
        result = json.dumps({'question': None, 'clarification': 'Which country?'})
        with patch.object(assistant, 'client_for', return_value=self.fake_client(result)):
            self.assertEqual(assistant.resolve_follow_up('What about there?', ['Rwanda and Burundi'], 'test')['clarification'], 'Which country?')

if __name__ == '__main__': unittest.main()
