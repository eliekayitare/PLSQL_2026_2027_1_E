import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { api } from '@/api/endpoints';
import { extractUser, normalizeToken, type AuthUser, type Role } from '@/api/types';

interface AuthContextValue {
  user: AuthUser | null;
  token: string | null;
  loading: boolean;
  error: string | null;
  login: (username: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
  hasRole: (...roles: Role[]) => boolean;
}

const AuthContext = createContext<AuthContextValue | null>(null);

const STORAGE_KEY = 'ddsp_session';

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<AuthUser | null>(null);
  const [token, setToken] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [restored, setRestored] = useState(false);

  useEffect(() => {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw) as { token: string; user: AuthUser };
        if (parsed?.token && parsed?.user) {
          setToken(parsed.token);
          setUser(parsed.user);
        }
      }
    } catch {
      localStorage.removeItem(STORAGE_KEY);
    }
    setRestored(true);
  }, []);

  const persist = (t: string | null, u: AuthUser | null) => {
    setToken(t);
    setUser(u);
    if (t && u) localStorage.setItem(STORAGE_KEY, JSON.stringify({ token: t, user: u }));
    else localStorage.removeItem(STORAGE_KEY);
  };

  const login = useCallback(async (username: string, password: string) => {
    setLoading(true);
    setError(null);
    try {
      const resp = await api.login(username, password);
      const t = normalizeToken(resp);
      const u = extractUser(resp);
      if (!t) throw new Error('Login response did not include a session token.');
      if (!u) throw new Error('Login response did not include a user profile.');
      persist(t, u);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Login failed');
      throw err;
    } finally {
      setLoading(false);
    }
  }, []);

  const logout = useCallback(async () => {
    try {
      await api.logout(token);
    } catch {
      // proceed with local sign-out even if the backend call fails
    }
    persist(null, null);
  }, [token]);

  const hasRole = useCallback((...roles: Role[]) => !!user && roles.includes(user.user_role), [user]);

  const value = useMemo(
    () => ({ user, token, loading, error, login, logout, hasRole }),
    [user, token, loading, error, login, logout, hasRole]
  );

  if (!restored) return null;

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used within AuthProvider');
  return ctx;
}
