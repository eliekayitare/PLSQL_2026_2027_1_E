import { useMemo, useState, type ReactNode } from 'react';
import {
  LayoutDashboard, Package, Boxes, Gavel, Database, History, BarChart3, MessageSquare,
  Users, Sun, Moon, LogOut, Menu, X, ShoppingCart, Truck,
} from 'lucide-react';
import { useAuth } from '@/context/AuthContext';
import { useTheme } from '@/context/ThemeContext';
import type { Role } from '@/api/types';

export interface NavItem {
  key: string;
  label: string;
  icon: ReactNode;
  roles: Role[];
}

export const NAV_ITEMS: NavItem[] = [
  { key: 'overview', label: 'Overview', icon: <LayoutDashboard className="h-4 w-4" />, roles: ['ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'] },
  { key: 'orders', label: 'Orders & Shipments', icon: <Package className="h-4 w-4" />, roles: ['ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'] },
  { key: 'catalog', label: 'Catalog & Reviews', icon: <Boxes className="h-4 w-4" />, roles: ['ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'] },
  { key: 'sla', label: 'SLA Strikes & Fines', icon: <Gavel className="h-4 w-4" />, roles: ['ADMIN', 'OFFICER', 'SELLER'] },
  { key: 'etl', label: 'Data ETL & Rejections', icon: <Database className="h-4 w-4" />, roles: ['ADMIN', 'OFFICER'] },
  { key: 'audit', label: 'Audit History', icon: <History className="h-4 w-4" />, roles: ['ADMIN', 'OFFICER'] },
  { key: 'analytics', label: 'Analytics & Predictions', icon: <BarChart3 className="h-4 w-4" />, roles: ['ADMIN', 'OFFICER', 'SELLER'] },
  { key: 'chat', label: 'Ask Your System', icon: <MessageSquare className="h-4 w-4" />, roles: ['ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'] },
  { key: 'users', label: 'User & Role Admin', icon: <Users className="h-4 w-4" />, roles: ['ADMIN'] },
];

export function useVisibleNav(): NavItem[] {
  const { user } = useAuth();
  return useMemo(() => {
    if (!user) return [];
    return NAV_ITEMS.filter((n) => n.roles.includes(user.user_role));
  }, [user]);
}

export function AppShell({ active, onNavigate, children }: { active: string; onNavigate: (k: string) => void; children: ReactNode }) {
  const { user, logout } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const nav = useVisibleNav();
  const [mobileOpen, setMobileOpen] = useState(false);

  const roleIcon =
    user?.user_role === 'COURIER' ? <Truck className="h-3 w-3" /> : user?.user_role === 'CUSTOMER' ? <ShoppingCart className="h-3 w-3" /> : null;

  const sidebar = (
    <div className="flex h-full flex-col">
      <div className="flex items-center gap-2.5 px-5 h-16 border-b shrink-0" style={{ borderColor: 'var(--c-border)' }}>
        <div className="flex h-8 w-8 items-center justify-center rounded-lg text-white shrink-0" style={{ backgroundColor: 'var(--c-primary)' }}>
          <Truck className="h-4 w-4" />
        </div>
        <div className="min-w-0">
          <p className="text-sm font-semibold leading-tight" style={{ color: 'var(--c-text)' }}>
            Delivery Delay &amp; Penalty
          </p>
          <p className="text-xs" style={{ color: 'var(--c-text-muted)' }}>
            Seller Penalty System
          </p>
        </div>
      </div>
      <nav className="flex-1 overflow-y-auto px-3 py-4 space-y-1">
        {nav.map((item) => {
          const isActive = active === item.key;
          return (
            <button
              key={item.key}
              onClick={() => {
                onNavigate(item.key);
                setMobileOpen(false);
              }}
              className={`w-full flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium transition-colors ${
                isActive ? 'text-white' : 'hover:bg-[var(--c-hover)]'
              }`}
              style={isActive ? { backgroundColor: 'var(--c-primary)', color: 'var(--c-primary-contrast)' } : { color: 'var(--c-text)' }}
              aria-current={isActive ? 'page' : undefined}
            >
              {item.icon}
              <span className="truncate">{item.label}</span>
            </button>
          );
        })}
      </nav>
      {user && (
        <div className="border-t px-4 py-3 shrink-0" style={{ borderColor: 'var(--c-border)' }}>
          <div className="flex items-center gap-3">
            <div
              className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-sm font-semibold"
              style={{ backgroundColor: 'var(--c-primary-soft)', color: 'var(--c-text)' }}
            >
              {user.full_name?.charAt(0)?.toUpperCase() ?? '?'}
            </div>
            <div className="min-w-0 flex-1">
              <p className="text-sm font-medium truncate" style={{ color: 'var(--c-text)' }}>
                {user.full_name}
              </p>
              <span
                className="inline-flex items-center gap-1 text-xs font-medium"
                style={{ color: 'var(--c-text-muted)' }}
              >
                {roleIcon}
                {user.user_role}
              </span>
            </div>
            <button
              onClick={() => void logout()}
              className="shrink-0 rounded-lg p-2 transition-colors hover:bg-[var(--c-hover)]"
              title="Log out"
              aria-label="Log out"
            >
              <LogOut className="h-4 w-4" style={{ color: 'var(--c-text-muted)' }} />
            </button>
          </div>
        </div>
      )}
    </div>
  );

  return (
    <div className="min-h-screen" style={{ backgroundColor: 'var(--c-canvas)' }}>
      {/* Desktop sidebar */}
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-64 border-r md:block" style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)' }}>
        {sidebar}
      </aside>

      {/* Mobile sidebar */}
      {mobileOpen && (
        <div className="fixed inset-0 z-40 md:hidden">
          <div className="absolute inset-0 bg-black/40" onClick={() => setMobileOpen(false)} />
          <aside className="absolute inset-y-0 left-0 w-72 border-r shadow-xl" style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)' }}>
            <button
              onClick={() => setMobileOpen(false)}
              className="absolute top-4 right-3 rounded p-1 hover:bg-[var(--c-hover)]"
              aria-label="Close menu"
            >
              <X className="h-4 w-4" />
            </button>
            {sidebar}
          </aside>
        </div>
      )}

      <div className="md:pl-64 flex flex-col min-h-screen">
        <header
          className="sticky top-0 z-20 flex h-16 items-center justify-between gap-3 border-b px-4 md:px-8"
          style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)' }}
        >
          <button
            className="rounded-lg p-2 hover:bg-[var(--c-hover)] md:hidden"
            onClick={() => setMobileOpen(true)}
            aria-label="Open menu"
          >
            <Menu className="h-5 w-5" />
          </button>
          <div className="flex-1" />
          <div className="flex items-center gap-2">
            <button
              onClick={toggleTheme}
              className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
              style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
              aria-label="Toggle light or dark mode"
            >
              {theme === 'light' ? <Moon className="h-4 w-4" /> : <Sun className="h-4 w-4" />}
              <span className="hidden sm:inline">{theme === 'light' ? 'Dark' : 'Light'} mode</span>
            </button>
            <button
              onClick={() => void logout()}
              className="inline-flex items-center gap-2 rounded-lg px-3 py-1.5 text-sm font-medium text-white transition-opacity hover:opacity-90"
              style={{ backgroundColor: 'var(--c-primary)' }}
            >
              <LogOut className="h-4 w-4" />
              <span className="hidden sm:inline">Logout</span>
            </button>
          </div>
        </header>
        <main className="flex-1 px-4 py-6 md:px-8 md:py-8">{children}</main>
      </div>
    </div>
  );
}
