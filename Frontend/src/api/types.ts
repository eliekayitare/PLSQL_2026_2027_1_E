export type Role = 'ADMIN' | 'OFFICER' | 'SELLER' | 'COURIER' | 'CUSTOMER';

export interface AuthUser {
  user_id: number | string;
  full_name: string;
  user_role: Role;
  account_status: 'ACTIVE' | 'INACTIVE';
  entity_id: number | string | null;
}

export interface LoginResponse {
  token?: string;
  session_token?: string;
  access_token?: string;
  user?: AuthUser;
  [key: string]: unknown;
}

export interface Order {
  order_id: number | string;
  customer_name?: string;
  customer_id?: number | string;
  seller_name?: string;
  seller_id?: number | string;
  product_name?: string;
  status?: string;
  placed_at?: string;
  promised_at?: string;
  delivered_at?: string | null;
  total_amount?: number;
  courier_name?: string | null;
  shipment_status?: string | null;
  delay_risk?: string | null;
  [key: string]: unknown;
}

export interface Product {
  product_id: number | string;
  seller_id?: number | string;
  seller_name?: string;
  name: string;
  category?: string;
  price?: number;
  stock?: number;
  status?: string;
  [key: string]: unknown;
}

export interface LedgerEntry {
  entry_id?: number | string;
  type: string;
  seller_id?: number | string;
  seller_name?: string;
  order_id?: number | string;
  reason?: string;
  amount?: number;
  status?: string;
  created_at?: string;
  [key: string]: unknown;
}

export interface EtlRejection {
  rejection_id: number | string;
  source_table?: string;
  row_ref?: string;
  reason: string;
  raw_data?: unknown;
  created_at?: string;
  [key: string]: unknown;
}

export interface AuditEntry {
  audit_id: number | string;
  table_name: string;
  record_id: number | string;
  action: string;
  actor?: string;
  performed_at?: string;
  old_value?: unknown;
  new_value?: unknown;
  [key: string]: unknown;
}

export interface AnalyticsSeries {
  name?: string;
  labels?: unknown[];
  values?: unknown[];
  data?: unknown[];
  [key: string]: unknown;
}

export interface Analytics {
  series?: AnalyticsSeries[];
  findings?: string[];
  metrics?: Array<Record<string, unknown>>;
  models?: Array<Record<string, unknown>>;
  [key: string]: unknown;
}

export interface ChatMessage {
  id: string;
  role: 'user' | 'assistant';
  text: string;
  table?: { columns: string[]; rows: unknown[][] } | null;
  meta?: unknown;
}

export interface SystemUser {
  user_id: number | string;
  username?: string;
  full_name: string;
  user_role: Role;
  account_status: 'ACTIVE' | 'INACTIVE';
  entity_id?: number | string | null;
  created_at?: string;
  [key: string]: unknown;
}

export function buildAuthHeaders(token: string | null): Record<string, string> {
  return token ? { Authorization: `Bearer ${token}` } : {};
}

export function normalizeToken(resp: LoginResponse): string {
  return resp.token ?? resp.session_token ?? resp.access_token ?? '';
}

export function extractUser(resp: LoginResponse): AuthUser | null {
  if (resp.user && typeof resp.user === 'object') return resp.user as AuthUser;
  const rest = { ...resp };
  delete rest.token;
  delete rest.session_token;
  delete rest.access_token;
  if (rest.user_role) return rest as unknown as AuthUser;
  return null;
}
