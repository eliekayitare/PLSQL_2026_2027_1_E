import { useState, type FormEvent } from 'react';
import { Truck, Sun, Moon, Lock, User } from 'lucide-react';
import { useAuth } from '@/context/AuthContext';
import { useTheme } from '@/context/ThemeContext';
import { Button, inputClass } from '@/components/ui';

export default function LoginPage() {
  const { login, loading, error } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');

  const onSubmit = (e: FormEvent) => {
    e.preventDefault();
    void login(username.trim(), password);
  };

  return (
    <div className="min-h-screen flex" style={{ backgroundColor: 'var(--c-canvas)' }}>
      <button
        onClick={toggleTheme}
        className="fixed top-4 right-4 z-10 inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
        style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)', backgroundColor: 'var(--c-card)' }}
      >
        {theme === 'light' ? <Moon className="h-4 w-4" /> : <Sun className="h-4 w-4" />}
        {theme === 'light' ? 'Dark' : 'Light'} mode
      </button>

      <div className="hidden lg:flex flex-1 flex-col justify-center px-16 xl:px-24" style={{ backgroundColor: 'var(--c-primary)' }}>
        <div className="max-w-lg">
          <div className="flex h-12 w-12 items-center justify-center rounded-xl bg-white/10 mb-6">
            <Truck className="h-6 w-6 text-white" />
          </div>
          <h1 className="text-3xl font-semibold text-white leading-tight">
            Online Shopping Delivery Delay &amp; Seller Penalty System
          </h1>
          <p className="mt-4 text-base text-white/70 leading-relaxed">
            Track shipments, enforce delivery SLAs, manage seller strikes, fines and buyer vouchers — with role-scoped
            access for admins, officers, sellers, couriers and customers.
          </p>
        </div>
      </div>

      <div className="flex flex-1 items-center justify-center px-6">
        <div className="w-full max-w-sm">
          <div className="lg:hidden flex items-center justify-center gap-2.5 mb-8">
            <div className="flex h-10 w-10 items-center justify-center rounded-lg text-white" style={{ backgroundColor: 'var(--c-primary)' }}>
              <Truck className="h-5 w-5" />
            </div>
            <span className="text-lg font-semibold" style={{ color: 'var(--c-text)' }}>
              Delivery Delay &amp; Penalty System
            </span>
          </div>

          <h2 className="text-2xl font-semibold tracking-tight" style={{ color: 'var(--c-text)' }}>
            Sign in
          </h2>
          <p className="mt-1.5 text-sm" style={{ color: 'var(--c-text-muted)' }}>
            Use your system account. Access is scoped to your role.
          </p>

          <form onSubmit={onSubmit} className="mt-8 space-y-4">
            <label className="block">
              <span className="block text-sm font-medium mb-1.5" style={{ color: 'var(--c-text)' }}>Username</span>
              <div className="relative">
                <User className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2" style={{ color: 'var(--c-text-muted)' }} />
                <input
                  type="text"
                  required
                  autoComplete="username"
                  value={username}
                  onChange={(e) => setUsername(e.target.value)}
                  placeholder="e.g. admin01"
                  className={`${inputClass} pl-9`}
                  style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
                />
              </div>
            </label>

            <label className="block">
              <span className="block text-sm font-medium mb-1.5" style={{ color: 'var(--c-text)' }}>Password</span>
              <div className="relative">
                <Lock className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2" style={{ color: 'var(--c-text-muted)' }} />
                <input
                  type="password"
                  required
                  autoComplete="current-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="Your password"
                  className={`${inputClass} pl-9`}
                  style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
                />
              </div>
            </label>

            {error && (
              <div
                role="alert"
                className="rounded-lg border px-3.5 py-2.5 text-sm break-words"
                style={{ backgroundColor: 'rgba(220,38,38,0.06)', borderColor: 'rgba(220,38,38,0.35)', color: '#B91C1C' }}
              >
                {error}
              </div>
            )}

            <Button type="submit" loading={loading} className="w-full">
              Sign in
            </Button>
          </form>
        </div>
      </div>
    </div>
  );
}
