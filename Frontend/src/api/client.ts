const BASE_URL = (import.meta.env.VITE_API_BASE_URL ?? 'http://localhost:8000').replace(/\/+$/, '');

export type ApiError = {
  message: string;
  status: number | null;
  detail: unknown;
};

export class HttpError extends Error {
  status: number | null;
  detail: unknown;

  constructor(message: string, status: number | null, detail: unknown) {
    super(message);
    this.name = 'HttpError';
    this.status = status;
    this.detail = detail;
  }
}

export function getBaseUrl(): string {
  return BASE_URL;
}

type Method = 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';

function buildHeaders(hasBody: boolean, token: string | null): HeadersInit {
  const headers: Record<string, string> = {};
  if (hasBody) headers['Content-Type'] = 'application/json';
  if (token) headers['Authorization'] = `Bearer ${token}`;
  return headers;
}

async function parseBody(res: Response): Promise<unknown> {
  const text = await res.text();
  if (!text) return null;
  try {
    return JSON.parse(text);
  } catch {
    return text;
  }
}

export async function request<T = unknown>(
  method: Method,
  path: string,
  opts: { body?: unknown; token?: string | null; query?: Record<string, string | number | undefined> } = {}
): Promise<T> {
  const url = new URL(`${BASE_URL}${path.startsWith('/') ? path : `/${path}`}`);
  if (opts.query) {
    for (const [k, v] of Object.entries(opts.query)) {
      if (v !== undefined && v !== null && v !== '') url.searchParams.set(k, String(v));
    }
  }

  let res: Response;
  try {
    res = await fetch(url.toString(), {
      method,
      headers: buildHeaders(opts.body !== undefined, opts.token ?? null),
      body: opts.body !== undefined ? JSON.stringify(opts.body) : undefined,
    });
  } catch {
    throw new HttpError(
      'Cannot reach the backend API. Check that the server is running and VITE_API_BASE_URL is correct.',
      null,
      null
    );
  }

  const body = await parseBody(res);

  if (!res.ok) {
    let message = `Request failed (${res.status})`;
    if (body && typeof body === 'object') {
      const b = body as Record<string, unknown>;
      const candidate = b.detail ?? b.message ?? b.error ?? b.error_message;
      if (typeof candidate === 'string' && candidate.trim()) message = candidate;
      else if (candidate) message = JSON.stringify(candidate);
      const ora = b.ora_error ?? b.ora ?? b.db_error;
      if (typeof ora === 'string' && ora.trim() && !message.includes(ora)) {
        message = `${message} — ${ora}`;
      }
    } else if (typeof body === 'string' && body.trim()) {
      message = body;
    }
    throw new HttpError(message, res.status, body);
  }

  return body as T;
}
