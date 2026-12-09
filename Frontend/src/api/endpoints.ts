import { request } from './client';
import type { LoginResponse, Order, Product, LedgerEntry, EtlRejection, AuditEntry, Analytics, SystemUser, Role } from './types';

export const api = {
  login: (username: string, password: string) =>
    request<LoginResponse>('POST', '/api/auth/login', { body: { username, password } }),

  logout: (token: string | null) => request<unknown>('POST', '/api/auth/logout', { token }),

  overview: (token: string | null) => request<Record<string, unknown>>('GET', '/api/overview', { token }),

  orders: (token: string | null) => request<Order[]>('GET', '/api/orders', { token }),

  placeOrder: (token: string | null, body: Record<string, unknown>) =>
    request<unknown>('POST', '/api/orders', { token, body }),

  cancelOrder: (token: string | null, orderId: number | string) =>
    request<unknown>('POST', `/api/orders/${orderId}/cancel`, { token }),

  packShipment: (token: string | null, orderId: number | string) =>
    request<unknown>('POST', `/api/shipments/${orderId}/pack`, { token }),

  assignCourier: (token: string | null, orderId: number | string, body: { courier_id: string | number; vehicle_type: string }) =>
    request<unknown>('POST', `/api/shipments/${orderId}/assign-courier`, { token, body }),

  pickupShipment: (token: string | null, orderId: number | string) =>
    request<unknown>('POST', `/api/shipments/${orderId}/pickup`, { token }),

  deliverShipment: (token: string | null, orderId: number | string) =>
    request<unknown>('POST', `/api/shipments/${orderId}/deliver`, { token }),

  products: (token: string | null) => request<Product[]>('GET', '/api/products', { token }),

  createProduct: (token: string | null, body: Record<string, unknown>) =>
    request<unknown>('POST', '/api/products', { token, body }),

  updateProduct: (token: string | null, id: number | string, body: Record<string, unknown>) =>
    request<unknown>('PUT', `/api/products/${id}`, { token, body }),

  deleteProduct: (token: string | null, id: number | string) =>
    request<unknown>('DELETE', `/api/products/${id}`, { token }),

  submitReview: (token: string | null, body: Record<string, unknown>) =>
    request<unknown>('POST', '/api/reviews', { token, body }),

  slaLedger: (token: string | null) => request<LedgerEntry[]>('GET', '/api/sla-ledger', { token }),

  withdraw: (token: string | null, sellerId: number | string) =>
    request<unknown>('POST', `/api/sellers/${sellerId}/withdraw`, { token }),

  reinstateSeller: (token: string | null, sellerId: number | string) =>
    request<unknown>('POST', `/api/sellers/${sellerId}/reinstate`, { token }),

  runEtl: (token: string | null) => request<unknown>('POST', '/api/etl/run', { token }),

  etlRejections: (token: string | null) => request<EtlRejection[]>('GET', '/api/etl/rejections', { token }),

  auditHistory: (token: string | null, query?: Record<string, string | number | undefined>) =>
    request<AuditEntry[]>('GET', '/api/audit-history', { token, query }),

  analytics: (token: string | null) => request<Analytics>('GET', '/api/analytics', { token }),

  chat: (token: string | null, prompt: string) =>
    request<Record<string, unknown>>('POST', '/api/chat', { token, body: { prompt } }),

  users: (token: string | null) => request<SystemUser[]>('GET', '/api/users', { token }),

  createUser: (token: string | null, body: Record<string, unknown>) =>
    request<unknown>('POST', '/api/users', { token, body }),

  updateUserStatus: (token: string | null, id: number | string, status: 'ACTIVE' | 'INACTIVE') =>
    request<unknown>('PATCH', `/api/users/${id}/status`, { token, body: { account_status: status } }),
};

export type { Role };
