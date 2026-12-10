"""Unit and smoke tests for the Delivery Delay & Seller Penalty backend API."""
from __future__ import annotations

import datetime
import decimal
import json
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

import oracledb
from django.http import JsonResponse
from django.test import Client, RequestFactory, SimpleTestCase, override_settings
from django.urls import reverse

from api.services import ai_chat_service, auth_service, oracle_service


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


class AuthEndpointTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()
        auth_service.clear_revoked_tokens()

    def tearDown(self) -> None:
        auth_service.clear_revoked_tokens()

    @patch('api.services.auth_service.oracle_service.call_proc')
    def test_login_calls_pkg_auth_with_sha256_and_returns_token_and_user(self, mock_call_proc: MagicMock) -> None:
        mock_call_proc.return_value = {
            'o_user_id': 3.0,
            'o_user_role': 'SELLER',
            'o_full_name': 'Prime Shop Seller',
            'o_entity_id': 7.0,
        }

        resp = self.client.post(
            '/api/auth/login',
            data=json.dumps({'username': 'seller1', 'password': 'Pass123!'}),
            content_type='application/json',
        )

        self.assertEqual(resp.status_code, 200)
        body = resp.json()
        self.assertTrue(body['ok'])
        self.assertTrue(body['token'])
        self.assertEqual(
            body['user'],
            {
                'user_id': 3,
                'full_name': 'Prime Shop Seller',
                'user_role': 'SELLER',
                'account_status': 'ACTIVE',
                'entity_id': 7,
            },
        )
        mock_call_proc.assert_called_once_with(
            'pkg_auth.authenticate_user',
            in_params={
                'p_username': 'seller1',
                'p_password_hash': auth_service.hash_password_sha256('Pass123!'),
            },
            out_types={
                'o_user_id': oracledb.NUMBER,
                'o_user_role': oracledb.STRING,
                'o_full_name': oracledb.STRING,
                'o_entity_id': oracledb.NUMBER,
            },
            commit=True,
        )

    def test_login_missing_fields_returns_400(self) -> None:
        resp = self.client.post('/api/auth/login', data=json.dumps({'username': ''}), content_type='application/json')
        self.assertEqual(resp.status_code, 400)
        self.assertFalse(resp.json()['ok'])

    @patch('api.services.auth_service.oracle_service.call_proc')
    def test_login_invalid_credentials_surfaces_ora_20001_401(self, mock_call_proc: MagicMock) -> None:
        mock_call_proc.side_effect = oracle_service.OracleServiceError(
            'Login Failed: Invalid credentials.', code='ORA-20001', status=401
        )
        resp = self.client.post(
            '/api/auth/login',
            data=json.dumps({'username': 'seller1', 'password': 'wrong'}),
            content_type='application/json',
        )
        self.assertEqual(resp.status_code, 401)
        self.assertEqual(resp.json()['code'], 'ORA-20001')

    @patch('api.services.auth_service.oracle_service.call_proc')
    def test_login_inactive_user_surfaces_ora_20001_403(self, mock_call_proc: MagicMock) -> None:
        mock_call_proc.side_effect = oracle_service.OracleServiceError(
            'Login Blocked: Account status is INACTIVE.', code='ORA-20001', status=403
        )
        resp = self.client.post(
            '/api/auth/login',
            data=json.dumps({'username': 'inactive_user', 'password': 'Pass123!'}),
            content_type='application/json',
        )
        self.assertEqual(resp.status_code, 403)
        self.assertEqual(resp.json()['code'], 'ORA-20001')

    def test_auth_me_requires_token(self) -> None:
        resp = self.client.get('/api/auth/me')
        self.assertEqual(resp.status_code, 401)
        self.assertEqual(resp.json()['code'], 'UNAUTHORIZED')

    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_auth_me_returns_active_user_and_logout_revokes_token(self, mock_fetch_one: MagicMock) -> None:
        mock_fetch_one.return_value = {
            'user_id': 1,
            'username': 'admin1',
            'full_name': 'System Admin',
            'email': 'admin@sla-market.local',
            'user_role': 'ADMIN',
            'account_status': 'ACTIVE',
            'entity_id': None,
        }
        token = auth_service.issue_token(
            {'user_id': 1, 'full_name': 'System Admin', 'user_role': 'ADMIN', 'entity_id': None}
        )

        me_resp = self.client.get('/api/auth/me', HTTP_AUTHORIZATION=f'Bearer {token}')
        self.assertEqual(me_resp.status_code, 200)
        self.assertEqual(me_resp.json()['user']['user_role'], 'ADMIN')

        logout_resp = self.client.post('/api/auth/logout', HTTP_AUTHORIZATION=f'Bearer {token}')
        self.assertEqual(logout_resp.status_code, 200)

        after_resp = self.client.get('/api/auth/me', HTTP_AUTHORIZATION=f'Bearer {token}')
        self.assertEqual(after_resp.status_code, 401)
        self.assertEqual(after_resp.json()['code'], 'TOKEN_REVOKED')

    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_auth_me_blocks_inactive_user_403(self, mock_fetch_one: MagicMock) -> None:
        mock_fetch_one.return_value = {
            'user_id': 6,
            'username': 'inactive_user',
            'full_name': 'Blocked User',
            'email': 'blocked@sla-market.local',
            'user_role': 'SELLER',
            'account_status': 'INACTIVE',
            'entity_id': 9,
        }
        token = auth_service.issue_token(
            {'user_id': 6, 'full_name': 'Blocked User', 'user_role': 'SELLER', 'entity_id': 9}
        )

        resp = self.client.get('/api/auth/me', HTTP_AUTHORIZATION=f'Bearer {token}')
        self.assertEqual(resp.status_code, 403)
        self.assertEqual(resp.json()['code'], 'ORA-20001')

    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_require_auth_enforces_role_rbac(self, mock_fetch_one: MagicMock) -> None:
        mock_fetch_one.return_value = {
            'user_id': 3,
            'username': 'seller1',
            'full_name': 'Prime Shop Seller',
            'email': 'seller1@sla-market.local',
            'user_role': 'SELLER',
            'account_status': 'ACTIVE',
            'entity_id': 7,
        }
        token = auth_service.issue_token(
            {'user_id': 3, 'full_name': 'Prime Shop Seller', 'user_role': 'SELLER', 'entity_id': 7}
        )

        @auth_service.require_auth(roles=('ADMIN',))
        def admin_only_view(_request):
            return JsonResponse({'ok': True})

        req = RequestFactory().get('/api/users', HTTP_AUTHORIZATION=f'Bearer {token}')
        resp = admin_only_view(req)
        self.assertEqual(resp.status_code, 403)
        self.assertEqual(json.loads(resp.content)['code'], 'FORBIDDEN')


def _make_user(user_id: int, role: str, entity_id: int | None = None, username: str = 'u1') -> dict:
    return {
        'user_id': user_id,
        'username': username,
        'full_name': f'{role} User',
        'email': f'{username}@sla-market.local',
        'user_role': role,
        'account_status': 'ACTIVE',
        'entity_id': entity_id,
    }


class ReadEndpointTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()
        auth_service.clear_revoked_tokens()

    def _auth_header(self, user: dict) -> str:
        token = auth_service.issue_token(user)
        return f'Bearer {token}'

    @patch('api.services.read_service.oracle_service.fetch_one')
    @patch('api.services.auth_service.fetch_active_user')
    def test_overview_scopes_by_seller_entity_id(self, mock_auth_user: MagicMock, mock_read_fetch: MagicMock) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth_user.return_value = seller
        mock_read_fetch.side_effect = [
            {'total_orders': 10, 'late_orders': 2, 'delay_risk_warnings': 1},
            {'total_strikes': 2, 'total_fines': 45.5, 'buyer_vouchers': 1},
        ]

        resp = self.client.get('/api/overview', HTTP_AUTHORIZATION=self._auth_header(seller))
        self.assertEqual(resp.status_code, 200)
        body = resp.json()
        self.assertEqual(body['total_orders'], 10)
        self.assertEqual(body['late_orders'], 2)
        self.assertEqual(body['late_rate'], 20.0)
        self.assertEqual(body['total_strikes'], 2)
        self.assertEqual(body['total_fines'], 45.5)

        first_sql, first_params = mock_read_fetch.call_args_list[0].args
        self.assertIn('v.seller_id = :eid', first_sql)
        self.assertEqual(first_params, {'eid': 7})

    @patch('api.services.read_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_orders_scopes_by_customer_entity_id(self, mock_auth_fetch: MagicMock, mock_fetch_all: MagicMock) -> None:
        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth_fetch.return_value = customer
        mock_fetch_all.return_value = [
            {
                'order_id': 99.0,
                'customer_id': 14.0,
                'customer_name': 'CUSTOMER User',
                'seller_id': 7.0,
                'seller_name': 'Prime Shop',
                'product_name': 'electronics #1',
                'status': 'PAID',
                'shipment_status': 'PAID',
                'placed_at': '2026-12-09T08:00:00',
                'promised_at': '2026-12-14',
                'delivered_at': None,
                'total_amount': 125.0,
                'courier_name': None,
                'delay_risk': 'NORMAL',
            }
        ]

        resp = self.client.get('/api/orders?limit=50', HTTP_AUTHORIZATION=self._auth_header(customer))
        self.assertEqual(resp.status_code, 200)
        rows = resp.json()
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]['order_id'], 99)
        sql, params = mock_fetch_all.call_args.args
        self.assertIn('o.customer_id = :eid', sql)
        self.assertEqual(params, {'lim': 50, 'eid': 14})

    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_sla_ledger_blocks_courier_403(self, mock_auth_fetch: MagicMock) -> None:
        courier = _make_user(4, 'COURIER', entity_id=2, username='courier1')
        mock_auth_fetch.return_value = courier

        resp = self.client.get('/api/sla-ledger', HTTP_AUTHORIZATION=self._auth_header(courier))
        self.assertEqual(resp.status_code, 403)
        self.assertEqual(resp.json()['code'], 'FORBIDDEN')

    @patch('api.services.read_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_sla_ledger_scopes_seller(self, mock_auth_fetch: MagicMock, mock_fetch_all: MagicMock) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth_fetch.return_value = seller
        mock_fetch_all.return_value = [
            {
                'entry_id': 12.0,
                'type': 'SELLER_STRIKE_FINE',
                'seller_id': 7.0,
                'seller_name': 'Prime Shop',
                'order_id': 99.0,
                'reason': 'Handover exceeded 48-hour SLA',
                'amount': 10.0,
                'strike_delta': 1.0,
                'status': 'ACTIVE',
                'created_at': '2026-12-09T09:00:00',
            }
        ]

        resp = self.client.get('/api/sla-ledger', HTTP_AUTHORIZATION=self._auth_header(seller))
        self.assertEqual(resp.status_code, 200)
        rows = resp.json()
        self.assertEqual(rows[0]['entry_id'], 12)
        sql, params = mock_fetch_all.call_args.args
        self.assertIn('l.seller_id = :eid', sql)
        self.assertEqual(params['eid'], 7)

    @patch('api.services.read_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_etl_rejections_allows_officer_and_blocks_seller(self, mock_auth_fetch: MagicMock, mock_fetch_all: MagicMock) -> None:
        officer = _make_user(2, 'OFFICER', username='officer1')
        mock_auth_fetch.return_value = officer
        mock_fetch_all.return_value = [
            {
                'rejection_id': 1.0,
                'source_table': 'STG_OLIST_ORDERS',
                'row_ref': 'RAW-001',
                'reason': 'INVALID_NUMERIC_PRICE_OR_WEIGHT',
                'raw_data': 'Price=-5',
                'created_at': '2026-12-09T09:00:00',
            }
        ]

        ok_resp = self.client.get('/api/etl/rejections', HTTP_AUTHORIZATION=self._auth_header(officer))
        self.assertEqual(ok_resp.status_code, 200)
        self.assertEqual(ok_resp.json()[0]['rejection_id'], 1)

        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth_fetch.return_value = seller
        deny_resp = self.client.get('/api/etl/rejections', HTTP_AUTHORIZATION=self._auth_header(seller))
        self.assertEqual(deny_resp.status_code, 403)

    @patch('api.services.read_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_audit_history_applies_query_filters_and_blocks_customer(
        self, mock_auth_fetch: MagicMock, mock_fetch_all: MagicMock
    ) -> None:
        admin = _make_user(1, 'ADMIN', username='admin1')
        mock_auth_fetch.return_value = admin
        mock_fetch_all.return_value = []

        resp = self.client.get(
            '/api/audit-history?table=orders&action=update',
            HTTP_AUTHORIZATION=self._auth_header(admin),
        )
        self.assertEqual(resp.status_code, 200)
        sql, params = mock_fetch_all.call_args.args
        self.assertIn('UPPER(h.table_name) = :tname', sql)
        self.assertIn('UPPER(h.action_type) = :act', sql)
        self.assertEqual(params['tname'], 'ORDERS')
        self.assertEqual(params['act'], 'UPDATE')

        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth_fetch.return_value = customer
        deny_resp = self.client.get('/api/audit-history', HTTP_AUTHORIZATION=self._auth_header(customer))
        self.assertEqual(deny_resp.status_code, 403)


class OrderAndShipmentActionTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()
        auth_service.clear_revoked_tokens()

    def _auth_header(self, user: dict) -> str:
        return f'Bearer {auth_service.issue_token(user)}'

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.write_service.oracle_service.fetch_one')
    @patch('api.services.auth_service.fetch_active_user')
    def test_place_order_calls_pkg_crud_ops_and_returns_201(
        self, mock_auth: MagicMock, mock_fetch_one: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth.return_value = customer
        mock_fetch_one.return_value = {'seller_id': 7}
        mock_call_proc.return_value = {'o_order_id': 321.0}

        resp = self.client.post(
            '/api/orders',
            data=json.dumps({'product_id': 10, 'quantity': 1}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(customer),
        )
        self.assertEqual(resp.status_code, 201)
        self.assertEqual(resp.json()['order_id'], 321)
        mock_call_proc.assert_called_once_with(
            'pkg_crud_ops.place_order',
            in_params={
                'p_actor_user_id': 5,
                'p_customer_id': 14,
                'p_product_id': 10,
                'p_seller_id': 7,
                'p_promised_days': 5,
            },
            out_types={'o_order_id': oracledb.NUMBER},
            commit=True,
        )

    @patch('api.services.auth_service.fetch_active_user')
    def test_place_order_blocks_seller_role_403(self, mock_auth: MagicMock) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller

        resp = self.client.post(
            '/api/orders',
            data=json.dumps({'product_id': 10}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(seller),
        )
        self.assertEqual(resp.status_code, 403)

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.auth_service.fetch_active_user')
    def test_place_order_surfaces_ora_20002_for_suspended_seller(
        self, mock_auth: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth.return_value = customer
        mock_call_proc.side_effect = oracle_service.OracleServiceError(
            'Order Blocked: Selected seller is currently SUSPENDED.', code='ORA-20002', status=400
        )

        resp = self.client.post(
            '/api/orders',
            data=json.dumps({'product_id': 10, 'seller_id': 7}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(customer),
        )
        self.assertEqual(resp.status_code, 400)
        self.assertEqual(resp.json()['code'], 'ORA-20002')

    @patch('api.services.write_service.oracle_service.execute_plsql')
    @patch('api.services.auth_service.fetch_active_user')
    def test_cancel_order_executes_plsql_with_customer_scope(
        self, mock_auth: MagicMock, mock_plsql: MagicMock
    ) -> None:
        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth.return_value = customer

        resp = self.client.post('/api/orders/99/cancel', HTTP_AUTHORIZATION=self._auth_header(customer))
        self.assertEqual(resp.status_code, 200)
        plsql, kwargs = mock_plsql.call_args.args[0], mock_plsql.call_args.kwargs
        self.assertIn("pkg_auth.assert_role(:p_actor_user_id, 'CUSTOMER')", plsql)
        self.assertEqual(kwargs['bind_params'], {'p_actor_user_id': 5, 'p_order_id': 99, 'p_scoped_cust_id': 14})

    @patch('api.services.write_service.oracle_service.execute_plsql')
    @patch('api.services.auth_service.fetch_active_user')
    def test_pack_shipment_executes_plsql_with_seller_scope(
        self, mock_auth: MagicMock, mock_plsql: MagicMock
    ) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller

        resp = self.client.post('/api/shipments/99/pack', HTTP_AUTHORIZATION=self._auth_header(seller))
        self.assertEqual(resp.status_code, 200)
        plsql, kwargs = mock_plsql.call_args.args[0], mock_plsql.call_args.kwargs
        self.assertIn("pkg_auth.assert_role(:p_actor_user_id, 'SELLER')", plsql)
        self.assertEqual(kwargs['bind_params'], {'p_actor_user_id': 3, 'p_order_id': 99, 'p_scoped_seller_id': 7})

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.auth_service.fetch_active_user')
    def test_assign_courier_surfaces_ora_20003_weight_limit(
        self, mock_auth: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        officer = _make_user(2, 'OFFICER', username='officer1')
        mock_auth.return_value = officer
        mock_call_proc.side_effect = oracle_service.OracleServiceError(
            'Rule Violation: Package weight (25000g) exceeds 20,000g motorbike limit.',
            code='ORA-20003',
            status=400,
        )

        resp = self.client.post(
            '/api/shipments/99/assign-courier',
            data=json.dumps({'courier_id': 1, 'vehicle_type': 'MOTORBIKE'}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(officer),
        )
        self.assertEqual(resp.status_code, 400)
        self.assertEqual(resp.json()['code'], 'ORA-20003')
        mock_call_proc.assert_called_once_with(
            'pkg_sla_ops.assign_courier_to_order',
            in_params={'p_actor_user_id': 2, 'p_order_id': 99, 'p_courier_id': 1},
            commit=True,
        )

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.auth_service.fetch_active_user')
    def test_pickup_and_deliver_call_pkg_sla_ops(
        self, mock_auth: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        courier = _make_user(4, 'COURIER', entity_id=1, username='courier1')
        mock_auth.return_value = courier

        p_resp = self.client.post('/api/shipments/99/pickup', HTTP_AUTHORIZATION=self._auth_header(courier))
        self.assertEqual(p_resp.status_code, 200)
        mock_call_proc.assert_called_with(
            'pkg_sla_ops.confirm_carrier_pickup',
            in_params={'p_actor_user_id': 4, 'p_order_id': 99},
            commit=True,
        )

        d_resp = self.client.post('/api/shipments/99/deliver', HTTP_AUTHORIZATION=self._auth_header(courier))
        self.assertEqual(d_resp.status_code, 200)
        mock_call_proc.assert_called_with(
            'pkg_sla_ops.record_customer_delivery',
            in_params={'p_actor_user_id': 4, 'p_order_id': 99},
            commit=True,
        )


class ProductAndReviewTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()
        auth_service.clear_revoked_tokens()

    def _auth_header(self, user: dict) -> str:
        return f'Bearer {auth_service.issue_token(user)}'

    @patch('api.services.read_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.fetch_active_user')
    def test_get_products_returns_catalog_rows(self, mock_auth: MagicMock, mock_fetch_all: MagicMock) -> None:
        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth.return_value = customer
        mock_fetch_all.return_value = [
            {
                'product_id': 11.0,
                'name': 'PRD-11',
                'category_id': 2.0,
                'category': 'electronics',
                'weight_g': 450.0,
                'price': 99.9,
                'unit_price': 99.9,
                'seller_id': 7.0,
                'seller_name': 'Prime Shop',
                'status': 'ACTIVE',
            }
        ]

        resp = self.client.get('/api/products', HTTP_AUTHORIZATION=self._auth_header(customer))
        self.assertEqual(resp.status_code, 200)
        rows = resp.json()
        self.assertEqual(rows[0]['product_id'], 11)
        self.assertEqual(rows[0]['category'], 'electronics')

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.write_service.oracle_service.fetch_one')
    @patch('api.services.auth_service.fetch_active_user')
    def test_create_product_calls_pkg_crud_ops_and_blocks_customer(
        self, mock_auth: MagicMock, mock_fetch_one: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller
        mock_fetch_one.return_value = {'category_id': 4}
        mock_call_proc.return_value = {'o_product_id': 88.0}

        resp = self.client.post(
            '/api/products',
            data=json.dumps({'name': 'Widget', 'category': 'electronics', 'price': 49.5, 'weight_g': 800}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(seller),
        )
        self.assertEqual(resp.status_code, 201)
        self.assertEqual(resp.json()['product_id'], 88)
        mock_call_proc.assert_called_once_with(
            'pkg_crud_ops.create_product',
            in_params={
                'p_actor_user_id': 3,
                'p_seller_id': 7,
                'p_category_id': 4,
                'p_weight_g': 800.0,
                'p_unit_price': 49.5,
            },
            out_types={'o_product_id': oracledb.NUMBER},
            commit=True,
        )

        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth.return_value = customer
        deny_resp = self.client.post(
            '/api/products',
            data=json.dumps({'price': 20}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(customer),
        )
        self.assertEqual(deny_resp.status_code, 403)

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.write_service.oracle_service.fetch_one')
    @patch('api.services.auth_service.fetch_active_user')
    def test_create_product_surfaces_ora_20002_suspended_seller(
        self, mock_auth: MagicMock, mock_fetch_one: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller
        mock_fetch_one.return_value = {'category_id': 4}
        mock_call_proc.side_effect = oracle_service.OracleServiceError(
            'Rule Violation: Suspended sellers cannot list new products.', code='ORA-20002', status=400
        )

        resp = self.client.post(
            '/api/products',
            data=json.dumps({'category': 'electronics', 'price': 25.0}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(seller),
        )
        self.assertEqual(resp.status_code, 400)
        self.assertEqual(resp.json()['code'], 'ORA-20002')

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.write_service.oracle_service.fetch_one')
    @patch('api.services.auth_service.fetch_active_user')
    def test_update_product_preserves_existing_weight_when_omitted(
        self, mock_auth: MagicMock, mock_fetch_one: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller
        mock_fetch_one.return_value = {'weight_g': 1250.0, 'unit_price': 40.0}

        resp = self.client.put(
            '/api/products/11',
            data=json.dumps({'price': 55.0}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(seller),
        )
        self.assertEqual(resp.status_code, 200)
        mock_call_proc.assert_called_once_with(
            'pkg_crud_ops.update_product_price_weight',
            in_params={'p_actor_user_id': 3, 'p_product_id': 11, 'p_weight_g': 1250.0, 'p_unit_price': 55.0},
            commit=True,
        )

    @patch('api.services.write_service.oracle_service.execute_plsql')
    @patch('api.services.auth_service.fetch_active_user')
    def test_delete_product_surfaces_ora_02292_conflict(
        self, mock_auth: MagicMock, mock_plsql: MagicMock
    ) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller
        mock_plsql.side_effect = oracle_service.OracleServiceError(
            'integrity constraint violated - child record found', code='ORA-02292', status=409
        )

        resp = self.client.delete('/api/products/11', HTTP_AUTHORIZATION=self._auth_header(seller))
        self.assertEqual(resp.status_code, 409)
        self.assertEqual(resp.json()['code'], 'ORA-02292')

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.write_service.oracle_service.fetch_one')
    @patch('api.services.auth_service.fetch_active_user')
    def test_submit_review_resolves_order_from_product_and_surfaces_ora_20005(
        self, mock_auth: MagicMock, mock_fetch_one: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth.return_value = customer
        mock_fetch_one.return_value = {'order_id': 99}

        ok_resp = self.client.post(
            '/api/reviews',
            data=json.dumps({'product_id': 11, 'rating': 5, 'comment': 'Fast delivery'}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(customer),
        )
        self.assertEqual(ok_resp.status_code, 200)
        mock_call_proc.assert_called_once_with(
            'pkg_crud_ops.submit_review',
            in_params={'p_actor_user_id': 5, 'p_order_id': 99, 'p_review_score': 5, 'p_comment': 'Fast delivery'},
            commit=True,
        )

        mock_call_proc.side_effect = oracle_service.OracleServiceError(
            'Cannot review an order before delivery.', code='ORA-20005', status=400
        )
        err_resp = self.client.post(
            '/api/reviews',
            data=json.dumps({'order_id': 99, 'review_score': 4}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(customer),
        )
        self.assertEqual(err_resp.status_code, 400)
        self.assertEqual(err_resp.json()['code'], 'ORA-20005')


class AdminAndSellerOpsTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()
        auth_service.clear_revoked_tokens()

    def _auth_header(self, user: dict) -> str:
        return f'Bearer {auth_service.issue_token(user)}'

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.write_service.oracle_service.fetch_one')
    @patch('api.services.auth_service.fetch_active_user')
    def test_seller_withdraw_uses_balance_fallback_and_surfaces_ora_20004(
        self, mock_auth: MagicMock, mock_fetch_one: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller
        mock_fetch_one.return_value = {'payout_balance': 250.0}

        ok_resp = self.client.post('/api/sellers/7/withdraw', HTTP_AUTHORIZATION=self._auth_header(seller))
        self.assertEqual(ok_resp.status_code, 200)
        mock_call_proc.assert_called_once_with(
            'pkg_sla_ops.withdraw_seller_payout',
            in_params={'p_actor_user_id': 3, 'p_seller_id': 7, 'p_amount': 250.0},
            commit=True,
        )

        # Ownership check for another seller ID
        deny_resp = self.client.post('/api/sellers/8/withdraw', HTTP_AUTHORIZATION=self._auth_header(seller))
        self.assertEqual(deny_resp.status_code, 403)

        # Suspended seller ORA-20004 surfaced
        mock_call_proc.side_effect = oracle_service.OracleServiceError(
            'Payout Frozen: Seller account is SUSPENDED.', code='ORA-20004', status=400
        )
        err_resp = self.client.post(
            '/api/sellers/7/withdraw',
            data=json.dumps({'amount': 100}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(seller),
        )
        self.assertEqual(err_resp.status_code, 400)
        self.assertEqual(err_resp.json()['code'], 'ORA-20004')

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.auth_service.fetch_active_user')
    def test_reinstate_seller_requires_admin_and_calls_pkg_sla_ops(
        self, mock_auth: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller
        deny = self.client.post('/api/sellers/7/reinstate', HTTP_AUTHORIZATION=self._auth_header(seller))
        self.assertEqual(deny.status_code, 403)

        admin = _make_user(1, 'ADMIN', username='admin1')
        mock_auth.return_value = admin
        ok = self.client.post('/api/sellers/7/reinstate', HTTP_AUTHORIZATION=self._auth_header(admin))
        self.assertEqual(ok.status_code, 200)
        mock_call_proc.assert_called_once_with(
            'pkg_sla_ops.reinstate_seller',
            in_params={'p_actor_user_id': 1, 'p_seller_id': 7},
            commit=True,
        )

    @patch('api.services.write_service.oracle_service.execute_plsql')
    @patch('api.services.auth_service.fetch_active_user')
    def test_etl_run_calls_pkg_etl_olist_for_officer_and_blocks_customer(
        self, mock_auth: MagicMock, mock_plsql: MagicMock
    ) -> None:
        officer = _make_user(2, 'OFFICER', username='officer1')
        mock_auth.return_value = officer
        ok = self.client.post('/api/etl/run', HTTP_AUTHORIZATION=self._auth_header(officer))
        self.assertEqual(ok.status_code, 200)
        plsql, kwargs = mock_plsql.call_args.args[0], mock_plsql.call_args.kwargs
        self.assertIn('pkg_etl_olist.run_etl_cleaning', plsql)
        self.assertEqual(kwargs['bind_params'], {'p_actor_user_id': 2, 'p_batch_limit': 500})

        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        mock_auth.return_value = customer
        deny = self.client.post('/api/etl/run', HTTP_AUTHORIZATION=self._auth_header(customer))
        self.assertEqual(deny.status_code, 403)

    @patch('api.services.write_service.oracle_service.execute_plsql')
    @patch('api.services.read_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.fetch_active_user')
    def test_users_list_create_and_status_toggle_for_admin(
        self, mock_auth: MagicMock, mock_fetch_all: MagicMock, mock_plsql: MagicMock
    ) -> None:
        admin = _make_user(1, 'ADMIN', username='admin1')
        mock_auth.return_value = admin
        mock_fetch_all.return_value = [
            {
                'user_id': 1.0,
                'username': 'admin1',
                'full_name': 'System Admin',
                'email': 'admin@sla-market.local',
                'user_role': 'ADMIN',
                'account_status': 'ACTIVE',
                'entity_id': None,
                'created_at': '2026-12-09',
            }
        ]

        list_resp = self.client.get('/api/users', HTTP_AUTHORIZATION=self._auth_header(admin))
        self.assertEqual(list_resp.status_code, 200)
        self.assertEqual(list_resp.json()[0]['user_id'], 1)

        mock_plsql.return_value = {'o_user_id': 22.0}
        create_resp = self.client.post(
            '/api/users',
            data=json.dumps(
                {
                    'username': 'seller2',
                    'full_name': 'Second Seller',
                    'password': 'Password123!',
                    'user_role': 'SELLER',
                }
            ),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(admin),
        )
        self.assertEqual(create_resp.status_code, 201)
        self.assertEqual(create_resp.json()['user_id'], 22)
        bind_params = mock_plsql.call_args.kwargs['bind_params']
        self.assertEqual(bind_params['p_password_hash'], auth_service.hash_password_sha256('Password123!'))

    @patch('api.services.write_service.oracle_service.call_proc')
    @patch('api.services.auth_service.fetch_active_user')
    def test_user_status_patch_calls_pkg_crud_ops(
        self, mock_auth: MagicMock, mock_call_proc: MagicMock
    ) -> None:
        admin = _make_user(1, 'ADMIN', username='admin1')
        mock_auth.return_value = admin

        resp = self.client.patch(
            '/api/users/6/status',
            data=json.dumps({'account_status': 'INACTIVE'}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(admin),
        )
        self.assertEqual(resp.status_code, 200)
        mock_call_proc.assert_called_once_with(
            'pkg_crud_ops.set_user_status',
            in_params={'p_actor_user_id': 1, 'p_target_uid': 6, 'p_new_status': 'INACTIVE'},
            commit=True,
        )


class AnalyticsEndpointTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()
        auth_service.clear_revoked_tokens()

    def _auth_header(self, user: dict) -> str:
        return f'Bearer {auth_service.issue_token(user)}'

    def _sample_ml_rows(self) -> list[dict]:
        rows = []
        for i in range(18):
            rows.append(
                {
                    'order_id': i + 1,
                    'order_status': 'DELIVERED',
                    'purchase_timestamp': '2026-11-01T10:00:00',
                    'promised_delivery_date': '2026-11-06',
                    'actual_delivery_at': f'2026-11-{3 + (i % 6):02d}T10:00:00',
                    'weight_g': 400 + i * 250,
                    'price': 50 + i * 10,
                    'freight_value': 12 + (i % 5) * 3,
                    'seller_state': 'SP',
                    'buyer_state': 'SP' if i % 2 == 0 else 'RJ',
                }
            )
        # Open shipment that should be scored and flagged DELAY_RISK_WARNING (promised in 1 day vs >2 day pred)
        rows.append(
            {
                'order_id': 999,
                'order_status': 'IN_TRANSIT',
                'purchase_timestamp': '2026-12-01T10:00:00',
                'promised_delivery_date': '2026-12-02',
                'actual_delivery_at': None,
                'weight_g': 4500,
                'price': 200,
                'freight_value': 30,
                'seller_state': 'SP',
                'buyer_state': 'BA',
            }
        )
        return rows

    @patch('api.services.auth_service.fetch_active_user')
    def test_analytics_blocks_customer_and_courier_403(self, mock_auth: MagicMock) -> None:
        for role in ('CUSTOMER', 'COURIER'):
            user = _make_user(5, role, entity_id=14, username=role.lower())
            mock_auth.return_value = user
            resp = self.client.get('/api/analytics', HTTP_AUTHORIZATION=self._auth_header(user))
            self.assertEqual(resp.status_code, 403)

    @patch('api.services.analytics_service.oracle_service.execute_dml')
    @patch('api.services.analytics_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.fetch_active_user')
    def test_analytics_trains_models_updates_shipments_and_returns_charts(
        self, mock_auth: MagicMock, mock_fetch_all: MagicMock, mock_execute_dml: MagicMock
    ) -> None:
        officer = _make_user(2, 'OFFICER', username='officer1')
        mock_auth.return_value = officer
        mock_execute_dml.return_value = 1

        delay_stats = [
            {'category_name': 'electronics', 'buyer_state': 'RJ', 'seller_state': 'SP', 'total_orders': 12, 'avg_delivery_days': 6.4, 'late_orders': 3},
        ]
        monthly_trends = [
            {'order_month': '2026-11', 'order_count': 18, 'avg_handover_hours': 22.5, 'avg_transit_days': 4.2},
        ]
        seller_sla = [
            {'seller_id': 7, 'shop_name': 'Prime Shop', 'seller_state': 'SP', 'seller_status': 'ACTIVE', 'monthly_strikes': 2, 'total_orders': 18, 'late_handovers': 2, 'total_fines': 25.0},
        ]
        mock_fetch_all.side_effect = [delay_stats, monthly_trends, seller_sla, self._sample_ml_rows()]

        resp = self.client.get('/api/analytics', HTTP_AUTHORIZATION=self._auth_header(officer))
        self.assertEqual(resp.status_code, 200)
        body = resp.json()
        self.assertTrue(body['ok'])
        self.assertEqual(body['data_source'], 'oracle')
        self.assertGreaterEqual(len(body['series']), 3)
        self.assertEqual(len(body['models']), 2)
        self.assertEqual({m['model'] for m in body['models']}, {'Linear Regression', 'Random Forest Regressor'})
        self.assertEqual(body['updated_shipments'], 1)
        self.assertEqual(body['flagged_warnings'], 1)
        mock_execute_dml.assert_called_once()
        dml_params = mock_execute_dml.call_args.args[1]
        self.assertEqual(dml_params['oid'], 999)
        self.assertEqual(dml_params['flag'], 'DELAY_RISK_WARNING')

    @patch('api.services.analytics_service.load_olist_csv_sample')
    @patch('api.services.analytics_service.oracle_service.execute_dml')
    @patch('api.services.analytics_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.fetch_active_user')
    def test_analytics_uses_csv_fallback_when_oracle_history_sparse(
        self,
        mock_auth: MagicMock,
        mock_fetch_all: MagicMock,
        mock_execute_dml: MagicMock,
        mock_csv_loader: MagicMock,
    ) -> None:
        import pandas as pd

        admin = _make_user(1, 'ADMIN', username='admin1')
        mock_auth.return_value = admin
        mock_execute_dml.return_value = 0

        # Empty Oracle views + sparse Oracle orders, plus synthetic CSV fallback
        mock_fetch_all.side_effect = [[], [], [], []]
        mock_csv_loader.return_value = pd.DataFrame(self._sample_ml_rows()[:18])

        resp = self.client.get('/api/analytics', HTTP_AUTHORIZATION=self._auth_header(admin))
        self.assertEqual(resp.status_code, 200)
        body = resp.json()
        self.assertEqual(body['data_source'], 'oracle+olist_csv_fallback')
        self.assertEqual(len(body['models']), 2)
        mock_csv_loader.assert_called_once()


class AiChatTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()
        auth_service.clear_revoked_tokens()

    def _auth_header(self, user: dict) -> str:
        return f'Bearer {auth_service.issue_token(user)}'

    def test_sql_firewall_rejects_mutations_semicolons_and_non_view_tables(self) -> None:
        unsafe_queries = [
            'DELETE FROM V_SELLER_SLA_SUMMARY',
            'INSERT INTO V_SELLER_SLA_SUMMARY VALUES (1)',
            'UPDATE V_ORDER_TRACKING_SUMMARY SET order_status = \'PAID\'',
            'DROP TABLE orders',
            'ALTER TABLE sellers ADD x NUMBER',
            'TRUNCATE TABLE orders',
            'MERGE INTO orders USING dual ON (1=1) WHEN MATCHED THEN DELETE',
            'CREATE TABLE foo (id NUMBER)',
            'BEGIN pkg_sla_ops.reinstate_seller(1, 7); END',
            'EXEC pkg_etl_olist.run_etl_cleaning(1)',
            'SELECT * FROM V_SELLER_SLA_SUMMARY; DROP TABLE orders',
            'SELECT * FROM V_SELLER_SLA_SUMMARY -- comment',
            'SELECT * FROM app_users',
            'SELECT * FROM orders',
            'SELECT 1 FROM dual',
        ]
        for sql in unsafe_queries:
            with self.assertRaises(ai_chat_service.SqlFirewallError, msg=f'Should reject: {sql}'):
                ai_chat_service.validate_readonly_sql(sql)

    def test_sql_firewall_accepts_valid_v_view_select_and_adds_limit(self) -> None:
        sql, views = ai_chat_service.validate_readonly_sql(
            'SELECT seller_id, shop_name, monthly_strikes FROM V_SELLER_SLA_SUMMARY ORDER BY monthly_strikes DESC'
        )
        self.assertEqual(views, ['V_SELLER_SLA_SUMMARY'])
        self.assertIn('FETCH FIRST 50 ROWS ONLY', sql)

    def test_role_scope_filters_and_restricts_views(self) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        scoped_sql, params = ai_chat_service.apply_role_scope(
            'SELECT seller_id, shop_name FROM V_SELLER_SLA_SUMMARY FETCH FIRST 50 ROWS ONLY',
            ['V_SELLER_SLA_SUMMARY'],
            seller,
        )
        self.assertIn('WHERE seller_id = :scope_eid', scoped_sql)
        self.assertEqual(params, {'scope_eid': 7})

        customer = _make_user(5, 'CUSTOMER', entity_id=14, username='buyer1')
        cust_sql, cust_params = ai_chat_service.apply_role_scope(
            'SELECT order_id, order_status FROM V_ORDER_TRACKING_SUMMARY FETCH FIRST 50 ROWS ONLY',
            ['V_ORDER_TRACKING_SUMMARY'],
            customer,
        )
        self.assertIn('WHERE customer_id = :scope_eid', cust_sql)
        self.assertEqual(cust_params, {'scope_eid': 14})

        # CUSTOMER cannot query V_SELLER_SLA_SUMMARY or V_ETL_REJECT_SUMMARY
        with self.assertRaises(ai_chat_service.SqlFirewallError):
            ai_chat_service.apply_role_scope(
                'SELECT * FROM V_SELLER_SLA_SUMMARY', ['V_SELLER_SLA_SUMMARY'], customer
            )
        with self.assertRaises(ai_chat_service.SqlFirewallError):
            ai_chat_service.apply_role_scope(
                'SELECT * FROM V_ETL_REJECT_SUMMARY', ['V_ETL_REJECT_SUMMARY'], customer
            )

    @patch('api.services.ai_chat_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.fetch_active_user')
    def test_chat_out_of_database_question_returns_explicit_fallback(
        self, mock_auth: MagicMock, mock_fetch_all: MagicMock
    ) -> None:
        admin = _make_user(1, 'ADMIN', username='admin1')
        mock_auth.return_value = admin

        resp = self.client.post(
            '/api/chat',
            data=json.dumps({'prompt': 'What is the capital of France and weather tomorrow?'}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(admin),
        )
        self.assertEqual(resp.status_code, 200)
        body = resp.json()
        self.assertEqual(body['answer'], ai_chat_service.NOT_AVAILABLE_MSG)
        self.assertIsNone(body['table'])
        mock_fetch_all.assert_not_called()

    @patch('api.services.ai_chat_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.fetch_active_user')
    def test_chat_empty_oracle_result_returns_explicit_fallback(
        self, mock_auth: MagicMock, mock_fetch_all: MagicMock
    ) -> None:
        officer = _make_user(2, 'OFFICER', username='officer1')
        mock_auth.return_value = officer
        mock_fetch_all.return_value = []

        resp = self.client.post(
            '/api/chat',
            data=json.dumps({'prompt': 'Which sellers have the most late handovers?'}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(officer),
        )
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(resp.json()['answer'], ai_chat_service.NOT_AVAILABLE_MSG)
        self.assertIsNone(resp.json()['table'])

    @patch('api.services.ai_chat_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.fetch_active_user')
    def test_chat_returns_grounded_answer_and_table_scoped_to_seller(
        self, mock_auth: MagicMock, mock_fetch_all: MagicMock
    ) -> None:
        seller = _make_user(3, 'SELLER', entity_id=7, username='seller1')
        mock_auth.return_value = seller
        mock_fetch_all.return_value = [
            {'seller_id': 7, 'shop_name': 'Prime Shop', 'monthly_strikes': 2, 'total_fines': 40.0}
        ]

        resp = self.client.post(
            '/api/chat',
            data=json.dumps({'prompt': 'Show my seller strikes and fines'}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(seller),
        )
        self.assertEqual(resp.status_code, 200)
        body = resp.json()
        self.assertIn('Prime Shop', body['answer'])
        self.assertEqual(body['table']['columns'], ['seller_id', 'shop_name', 'monthly_strikes', 'total_fines'])
        self.assertEqual(body['table']['rows'], [[7, 'Prime Shop', 2, 40.0]])

        sql, params = mock_fetch_all.call_args.args
        self.assertIn('WHERE seller_id = :scope_eid', sql)
        self.assertEqual(params, {'scope_eid': 7})

    @patch('api.services.ai_chat_service._try_llm_nl_to_sql')
    @patch('api.services.ai_chat_service.oracle_service.fetch_all')
    @patch('api.services.auth_service.fetch_active_user')
    def test_chat_blocks_unsafe_llm_generated_sql_via_firewall(
        self, mock_auth: MagicMock, mock_fetch_all: MagicMock, mock_llm: MagicMock
    ) -> None:
        admin = _make_user(1, 'ADMIN', username='admin1')
        mock_auth.return_value = admin
        mock_llm.return_value = 'SELECT username, password_hash FROM app_users'

        resp = self.client.post(
            '/api/chat',
            data=json.dumps({'prompt': 'Show me user passwords'}),
            content_type='application/json',
            HTTP_AUTHORIZATION=self._auth_header(admin),
        )
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(resp.json()['answer'], ai_chat_service.NOT_AVAILABLE_MSG)
        mock_fetch_all.assert_not_called()


class EndToEndSmokeTests(SimpleTestCase):
    def setUp(self) -> None:
        self.client = Client()
        auth_service.clear_revoked_tokens()

    def test_all_named_api_routes_resolve(self) -> None:
        expected_routes = [
            ('api-health', {}),
            ('api-auth-login', {}),
            ('api-auth-logout', {}),
            ('api-auth-me', {}),
            ('api-overview', {}),
            ('api-orders', {}),
            ('api-order-cancel', {'order_id': 1}),
            ('api-shipment-pack', {'order_id': 1}),
            ('api-shipment-assign-courier', {'order_id': 1}),
            ('api-shipment-pickup', {'order_id': 1}),
            ('api-shipment-deliver', {'order_id': 1}),
            ('api-products', {}),
            ('api-product-detail', {'product_id': 1}),
            ('api-reviews', {}),
            ('api-sla-ledger', {}),
            ('api-seller-withdraw', {'seller_id': 1}),
            ('api-seller-reinstate', {'seller_id': 1}),
            ('api-etl-run', {}),
            ('api-etl-rejections', {}),
            ('api-audit-history', {}),
            ('api-analytics', {}),
            ('api-chat', {}),
            ('api-users', {}),
            ('api-user-status', {'user_id': 1}),
        ]
        for name, kwargs in expected_routes:
            path = reverse(name, kwargs=kwargs)
            self.assertTrue(path.startswith('/api/'), msg=f'Unexpected path for {name}: {path}')

    def test_cors_preflight_allows_react_frontend_origin(self) -> None:
        resp = self.client.options(
            '/api/auth/login',
            HTTP_ORIGIN='http://localhost:5173',
            HTTP_ACCESS_CONTROL_REQUEST_METHOD='POST',
            HTTP_ACCESS_CONTROL_REQUEST_HEADERS='authorization,content-type',
        )
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(resp.headers.get('Access-Control-Allow-Origin'), 'http://localhost:5173')

    def test_invalid_json_returns_structured_400(self) -> None:
        resp = self.client.post('/api/auth/login', data='{bad-json', content_type='application/json')
        self.assertEqual(resp.status_code, 400)
        body = resp.json()
        self.assertFalse(body['ok'])
        self.assertEqual(body['code'], 'VALIDATION_ERROR')

    @patch('api.services.auth_service.oracle_service.fetch_one')
    def test_fetch_active_user_avoids_oracle_reserved_uid_bind_name(self, mock_fetch_one: MagicMock) -> None:
        mock_fetch_one.return_value = _make_user(1, 'ADMIN', username='admin1')
        auth_service.fetch_active_user(1)
        sql, params = mock_fetch_one.call_args.args
        self.assertNotIn(':uid', sql.lower())
        self.assertIn(':p_user_id', sql)
        self.assertEqual(params, {'p_user_id': 1})
