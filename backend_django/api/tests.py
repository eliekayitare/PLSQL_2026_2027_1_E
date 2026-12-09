"""Unit and smoke tests for the Delivery Delay & Seller Penalty backend API."""
from django.test import Client, SimpleTestCase


class CoreHealthTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()

    def test_health_endpoint_returns_ok(self) -> None:
        resp = self.client.get('/api/health')
        self.assertEqual(resp.status_code, 200)
        body = resp.json()
        self.assertTrue(body['ok'])
        self.assertEqual(body['database'], 'oracle-thin')

    def test_unknown_endpoint_returns_json_404(self) -> None:
        resp = self.client.get('/api/does-not-exist')
        self.assertEqual(resp.status_code, 404)
        body = resp.json()
        self.assertFalse(body['ok'])
        self.assertEqual(body['code'], 'NOT_FOUND')
