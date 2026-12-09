"""Unit and smoke tests for the Delivery Delay & Seller Penalty backend API."""
from __future__ import annotations

import datetime
import decimal
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

import oracledb
from django.test import Client, SimpleTestCase, override_settings

from api.services import oracle_service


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


class OracleServiceTests(SimpleTestCase):
    def test_parse_ora_20001_invalid_credentials_maps_to_401(self) -> None:
        err = oracledb.DatabaseError(
            'ORA-20001: Login Failed: Invalid credentials.\nORA-06512: at "PKG_AUTH", line 45'
        )
        parsed = oracle_service.parse_oracle_error(err)
        self.assertEqual(parsed.code, 'ORA-20001')
        self.assertEqual(parsed.status, 401)
        self.assertEqual(parsed.message, 'Login Failed: Invalid credentials.')
        self.assertEqual(
            parsed.to_payload(),
            {
                'ok': False,
                'error': 'Login Failed: Invalid credentials.',
                'code': 'ORA-20001',
                'ora_error': 'ORA-20001',
            },
        )

    def test_parse_ora_20001_access_denied_maps_to_403(self) -> None:
        err = oracledb.DatabaseError(
            'ORA-20001: Access Denied: Role SELLER is not permitted for ADMIN action.\nORA-06512: at line 80'
        )
        parsed = oracle_service.parse_oracle_error(err)
        self.assertEqual(parsed.code, 'ORA-20001')
        self.assertEqual(parsed.status, 403)
        self.assertIn('Access Denied', parsed.message)

    def test_parse_ora_20003_weight_limit_strips_stack_and_maps_to_400(self) -> None:
        err = oracledb.DatabaseError(
            'ORA-20003: Rule Violation: Package weight (25000g) exceeds 20,000g motorbike limit.\n'
            'ORA-06512: at "PKG_SLA_OPS", line 331'
        )
        parsed = oracle_service.parse_oracle_error(err)
        self.assertEqual(parsed.code, 'ORA-20003')
        self.assertEqual(parsed.status, 400)
        self.assertEqual(parsed.message, 'Rule Violation: Package weight (25000g) exceeds 20,000g motorbike limit.')

    def test_parse_trigger_wrapped_ora_20004_extracts_inner_code(self) -> None:
        err = oracledb.DatabaseError(
            "ORA-04088: error during execution of trigger 'TRG_SELLER_5STRIKE'\n"
            'ORA-20004: Payout Frozen: Seller account is SUSPENDED.\n'
            'ORA-06512: at "PKG_SLA_OPS", line 379'
        )
        parsed = oracle_service.parse_oracle_error(err)
        self.assertEqual(parsed.code, 'ORA-20004')
        self.assertEqual(parsed.status, 400)
        self.assertEqual(parsed.message, 'Payout Frozen: Seller account is SUSPENDED.')

    def test_parse_fk_conflict_maps_to_409(self) -> None:
        err = oracledb.DatabaseError('ORA-02292: integrity constraint (FK_ORDER_ITEM_PROD) violated - child record found')
        parsed = oracle_service.parse_oracle_error(err)
        self.assertEqual(parsed.code, 'ORA-02292')
        self.assertEqual(parsed.status, 409)

    def test_parse_driver_dpy_error_maps_to_503(self) -> None:
        err = oracledb.DatabaseError('DPY-6005: cannot connect to database (Connection refused)')
        parsed = oracle_service.parse_oracle_error(err)
        self.assertEqual(parsed.code, 'DPY-6005')
        self.assertEqual(parsed.status, 503)

    @override_settings(ORACLE_CONFIG={'user': '', 'password': '', 'dsn': ''})
    def test_missing_oracle_config_raises_503(self) -> None:
        with self.assertRaises(oracle_service.OracleServiceError) as ctx:
            oracle_service.get_connection()
        self.assertEqual(ctx.exception.status, 503)
        self.assertEqual(ctx.exception.code, 'ORACLE_CONFIG_ERROR')

    @override_settings(ORACLE_CONFIG={'user': 'u', 'password': 'p', 'dsn': 'localhost:1521/FREEPDB1'})
    @patch('api.services.oracle_service.oracledb.connect')
    def test_fetch_all_serializes_rows_and_closes_connection(self, mock_connect: MagicMock) -> None:
        mock_conn = MagicMock()
        mock_cur = MagicMock()
        mock_cur.description = [('ORDER_ID',), ('TOTAL_AMOUNT',), ('PLACED_AT',)]
        mock_cur.fetchall.return_value = [
            (decimal.Decimal('101'), decimal.Decimal('49.50'), datetime.datetime(2026, 12, 9, 8, 30, 0)),
        ]
        mock_conn.cursor.return_value.__enter__.return_value = mock_cur
        mock_connect.return_value = mock_conn

        rows = oracle_service.fetch_all('SELECT order_id, total_amount, placed_at FROM orders WHERE order_id = :id', {'id': 101})

        self.assertEqual(
            rows,
            [{'order_id': 101.0, 'total_amount': 49.5, 'placed_at': '2026-12-09T08:30:00'}],
        )
        mock_conn.close.assert_called_once()

    @override_settings(ORACLE_CONFIG={'user': 'u', 'password': 'p', 'dsn': 'localhost:1521/FREEPDB1'})
    @patch('api.services.oracle_service.oracledb.connect')
    def test_call_proc_commits_on_success_and_returns_out_vars(self, mock_connect: MagicMock) -> None:
        mock_conn = MagicMock()
        mock_cur = MagicMock()
        mock_cur.var.side_effect = lambda _t: SimpleNamespace(getvalue=lambda: decimal.Decimal('77'))
        mock_conn.cursor.return_value.__enter__.return_value = mock_cur
        mock_connect.return_value = mock_conn

        out = oracle_service.call_proc(
            'pkg_crud_ops.place_order',
            in_params={'p_actor_user_id': 5, 'p_customer_id': 1, 'p_product_id': 10, 'p_seller_id': 2},
            out_types={'o_order_id': oracledb.NUMBER},
        )

        self.assertEqual(out, {'o_order_id': 77.0})
        mock_cur.callproc.assert_called_once()
        mock_conn.commit.assert_called_once()
        mock_conn.rollback.assert_not_called()
        mock_conn.close.assert_called_once()

    @override_settings(ORACLE_CONFIG={'user': 'u', 'password': 'p', 'dsn': 'localhost:1521/FREEPDB1'})
    @patch('api.services.oracle_service.oracledb.connect')
    def test_call_proc_rolls_back_and_raises_clean_error_on_ora_failure(self, mock_connect: MagicMock) -> None:
        mock_conn = MagicMock()
        mock_cur = MagicMock()
        mock_cur.callproc.side_effect = oracledb.DatabaseError(
            'ORA-20002: Order Blocked: Selected seller is currently SUSPENDED.\nORA-06512: at line 196'
        )
        mock_conn.cursor.return_value.__enter__.return_value = mock_cur
        mock_connect.return_value = mock_conn

        with self.assertRaises(oracle_service.OracleServiceError) as ctx:
            oracle_service.call_proc('pkg_crud_ops.place_order', in_params={'p_actor_user_id': 5})

        self.assertEqual(ctx.exception.code, 'ORA-20002')
        self.assertEqual(ctx.exception.status, 400)
        mock_conn.commit.assert_not_called()
        mock_conn.rollback.assert_called_once()
        mock_conn.close.assert_called_once()
