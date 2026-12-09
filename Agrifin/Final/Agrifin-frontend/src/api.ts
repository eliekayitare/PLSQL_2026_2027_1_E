export interface Principal {
  username: string
  farmer_id: number | null
  farmer_name: string | null
  farmer_status: string | null
  district_name: string | null
  roles: string[]
}

export interface SessionResponse {
  authenticated: boolean
  principal: Principal | null
  csrfToken: string
}

export interface DashboardResponse {
  principal: Principal
  dashboard: Record<string, unknown>
}

let csrfToken = ''

export class ApiError extends Error {
  readonly status: number
  readonly fieldErrors?: Record<string, { message: string; code?: string }[]>

  constructor(
    message: string,
    status: number,
    fieldErrors?: Record<string, { message: string; code?: string }[]>,
  ) {
    super(message)
    this.name = 'ApiError'
    this.status = status
    this.fieldErrors = fieldErrors
  }
}

export async function initializeSession(): Promise<SessionResponse> {
  const session = await request<SessionResponse>('/api/v1/session/')
  csrfToken = session.csrfToken
  return session
}

export async function signIn(
  username: string,
  password: string,
): Promise<{ principal: Principal; csrfToken: string }> {
  const response = await request<{ principal: Principal; csrfToken: string }>(
    '/api/v1/login/',
    {
      method: 'POST',
      body: JSON.stringify({ username, password }),
    },
  )
  csrfToken = response.csrfToken
  return response
}

export async function signOut(): Promise<void> {
  await request<void>('/api/v1/logout/', { method: 'DELETE' })
  csrfToken = ''
}

export async function request<T>(
  url: string,
  options: RequestInit = {},
): Promise<T> {
  const method = (options.method ?? 'GET').toUpperCase()
  const headers = new Headers(options.headers)
  if (options.body && !headers.has('Content-Type')) {
    headers.set('Content-Type', 'application/json')
  }
  if (!['GET', 'HEAD', 'OPTIONS', 'TRACE'].includes(method) && csrfToken) {
    headers.set('X-CSRFToken', csrfToken)
  }

  const response = await fetch(url, {
    ...options,
    credentials: 'same-origin',
    headers,
  })
  if (response.status === 204) {
    return undefined as T
  }

  const payload = (await response.json().catch(() => ({}))) as {
    error?: unknown
    errors?: unknown
    [key: string]: unknown
  }
  if (!response.ok) {
    const message =
      typeof payload.error === 'string'
        ? payload.error
        : 'The request could not be completed.'
    const fieldErrors =
      payload.errors && typeof payload.errors === 'object'
        ? (payload.errors as Record<
            string,
            { message: string; code?: string }[]
          >)
        : undefined
    throw new ApiError(message, response.status, fieldErrors)
  }
  return payload as T
}

export function updateCsrfToken(token: string): void {
  csrfToken = token
}
