import { useEffect, type ReactNode } from 'react';
import { X, AlertTriangle, Loader2, Inbox, RefreshCw } from 'lucide-react';

export function Card({ children, className = '' }: { children: ReactNode; className?: string }) {
  return (
    <div
      className={`rounded-xl border shadow-sm ${className}`}
      style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)' }}
    >
      {children}
    </div>
  );
}

export function PageHeader({ title, subtitle, actions }: { title: string; subtitle?: string; actions?: ReactNode }) {
  return (
    <div className="flex flex-wrap items-start justify-between gap-4 mb-6">
      <div>
        <h1 className="text-xl font-semibold tracking-tight" style={{ color: 'var(--c-text)' }}>
          {title}
        </h1>
        {subtitle && (
          <p className="text-sm mt-1" style={{ color: 'var(--c-text-muted)' }}>
            {subtitle}
          </p>
        )}
      </div>
      {actions && <div className="flex items-center gap-2">{actions}</div>}
    </div>
  );
}

export function ErrorBanner({ message, onDismiss }: { message: string; onDismiss?: () => void }) {
  if (!message) return null;
  const oraMatch = message.match(/ORA-\d{4,5}/);
  return (
    <div
      role="alert"
      className="mb-4 flex items-start gap-3 rounded-lg border px-4 py-3 text-sm"
      style={{ backgroundColor: 'rgba(220,38,38,0.06)', borderColor: 'rgba(220,38,38,0.35)', color: '#B91C1C' }}
    >
      <AlertTriangle className="h-4 w-4 mt-0.5 shrink-0" />
      <div className="flex-1 min-w-0">
        {oraMatch && (
          <span className="font-mono font-semibold mr-2 px-1.5 py-0.5 rounded bg-red-600/10 border border-red-600/30">
            {oraMatch[0]}
          </span>
        )}
        <span className="break-words">{message}</span>
      </div>
      {onDismiss && (
        <button
          onClick={onDismiss}
          className="shrink-0 rounded p-0.5 hover:bg-red-600/10 transition-colors"
          aria-label="Dismiss error"
        >
          <X className="h-4 w-4" />
        </button>
      )}
    </div>
  );
}

export function SuccessBanner({ message, onDismiss }: { message: string; onDismiss?: () => void }) {
  if (!message) return null;
  return (
    <div
      className="mb-4 flex items-start gap-3 rounded-lg border px-4 py-3 text-sm"
      style={{ backgroundColor: 'rgba(16,185,129,0.07)', borderColor: 'rgba(16,185,129,0.35)', color: '#047857' }}
    >
      <span className="flex-1 break-words">{message}</span>
      {onDismiss && (
        <button
          onClick={onDismiss}
          className="shrink-0 rounded p-0.5 hover:bg-emerald-600/10 transition-colors"
          aria-label="Dismiss"
        >
          <X className="h-4 w-4" />
        </button>
      )}
    </div>
  );
}

export function Spinner({ label }: { label?: string }) {
  return (
    <div className="flex flex-col items-center justify-center gap-3 py-14">
      <Loader2 className="h-6 w-6 animate-spin" style={{ color: 'var(--c-text-muted)' }} />
      {label && (
        <p className="text-sm" style={{ color: 'var(--c-text-muted)' }}>
          {label}
        </p>
      )}
    </div>
  );
}

export function EmptyState({ title, hint }: { title: string; hint?: string }) {
  return (
    <div className="flex flex-col items-center justify-center gap-2 py-14 text-center">
      <Inbox className="h-8 w-8" style={{ color: 'var(--c-text-muted)' }} />
      <p className="text-sm font-medium" style={{ color: 'var(--c-text)' }}>
        {title}
      </p>
      {hint && (
        <p className="text-sm max-w-sm" style={{ color: 'var(--c-text-muted)' }}>
          {hint}
        </p>
      )}
    </div>
  );
}

export function LoadError({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return (
    <div className="flex flex-col items-center justify-center gap-3 py-14 text-center">
      <AlertTriangle className="h-8 w-8 text-amber-600" />
      <p className="text-sm font-medium" style={{ color: 'var(--c-text)' }}>
        Could not load data
      </p>
      <p className="text-sm max-w-md break-words" style={{ color: 'var(--c-text-muted)' }}>
        {message}
      </p>
      {onRetry && (
        <button
          onClick={onRetry}
          className="mt-1 inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
          style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
        >
          <RefreshCw className="h-3.5 w-3.5" /> Retry
        </button>
      )}
    </div>
  );
}

const TONES: Record<string, { bg: string; fg: string; border: string }> = {
  success: { bg: 'rgba(16,185,129,0.1)', fg: '#047857', border: 'rgba(16,185,129,0.3)' },
  warning: { bg: 'rgba(245,158,11,0.12)', fg: '#B45309', border: 'rgba(245,158,11,0.3)' },
  danger: { bg: 'rgba(220,38,38,0.1)', fg: '#B91C1C', border: 'rgba(220,38,38,0.3)' },
  neutral: { bg: 'var(--c-primary-soft)', fg: 'var(--c-text-muted)', border: 'var(--c-border)' },
  info: { bg: 'rgba(59,130,246,0.1)', fg: '#1D4ED8', border: 'rgba(59,130,246,0.3)' },
};

export function toneForStatus(status?: string | null): keyof typeof TONES {
  const s = (status ?? '').toUpperCase();
  if (/DELIVERED|ACTIVE|ON.?TIME|PACKED|READY|COMPLETED|SUCCESS|CLEAN/.test(s)) return 'success';
  if (/SHIPPED|IN.?TRANSIT|PENDING|REVIEW|WARN|DELAYED|RISK|QUARANTINE|PROCESS/.test(s)) return 'warning';
  if (/CANCEL|SUSPEND|FAIL|REJECT|RETURN|LATE|STRIKE|INACTIVE|ERROR/.test(s)) return 'danger';
  if (/ASSIGN|PICKUP|VOUCHER|FINE/.test(s)) return 'info';
  return 'neutral';
}

export function Badge({ status, tone }: { status?: string | number | null; tone?: keyof typeof TONES }) {
  const t = TONES[tone ?? toneForStatus(String(status ?? ''))];
  return (
    <span
      className="inline-flex items-center rounded-full border px-2 py-0.5 text-xs font-medium whitespace-nowrap"
      style={{ backgroundColor: t.bg, color: t.fg, borderColor: t.border }}
    >
      {status == null || status === '' ? '—' : String(status)}
    </span>
  );
}

export function Button({
  children,
  onClick,
  variant = 'primary',
  type = 'button',
  disabled,
  loading,
  className = '',
}: {
  children: ReactNode;
  onClick?: () => void;
  variant?: 'primary' | 'outline' | 'ghost' | 'danger';
  type?: 'button' | 'submit';
  disabled?: boolean;
  loading?: boolean;
  className?: string;
}) {
  const base =
    'inline-flex items-center justify-center gap-2 rounded-lg px-3.5 py-2 text-sm font-medium transition-colors disabled:opacity-50 disabled:cursor-not-allowed';
  const styles: Record<string, string> = {
    primary: 'text-white',
    outline: 'border',
    ghost: '',
    danger: 'text-white',
  };
  const inline =
    variant === 'primary'
      ? { backgroundColor: 'var(--c-primary)' }
      : variant === 'danger'
        ? { backgroundColor: '#DC2626' }
        : variant === 'ghost'
          ? { color: 'var(--c-text)' }
          : { borderColor: 'var(--c-border)', color: 'var(--c-text)' };
  return (
    <button
      type={type}
      onClick={onClick}
      disabled={disabled || loading}
      className={`${base} ${styles[variant]} ${variant === 'outline' || variant === 'ghost' ? 'hover:bg-[var(--c-hover)]' : 'hover:opacity-90'} ${className}`}
      style={inline}
    >
      {loading && <Loader2 className="h-3.5 w-3.5 animate-spin" />}
      {children}
    </button>
  );
}

export function Field({
  label,
  children,
  required,
}: {
  label: string;
  children: ReactNode;
  required?: boolean;
}) {
  return (
    <label className="block">
      <span className="block text-sm font-medium mb-1.5" style={{ color: 'var(--c-text)' }}>
        {label}
        {required && <span className="text-red-600 ml-0.5">*</span>}
      </span>
      {children}
    </label>
  );
}

export const inputClass =
  'w-full rounded-lg border px-3 py-2 text-sm outline-none transition-colors focus:ring-2 focus:ring-blue-500/30';

export function Modal({
  open,
  onClose,
  title,
  children,
  width = 'max-w-md',
}: {
  open: boolean;
  onClose: () => void;
  title: string;
  children: ReactNode;
  width?: string;
}) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onClose]);

  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4" role="dialog" aria-modal="true">
      <div className="absolute inset-0 bg-black/40 backdrop-blur-[2px]" onClick={onClose} />
      <div
        className={`relative w-full ${width} rounded-xl border shadow-xl max-h-[90vh] overflow-y-auto`}
        style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)' }}
      >
        <div className="flex items-center justify-between px-5 py-4 border-b">
          <h2 className="text-base font-semibold" style={{ color: 'var(--c-text)' }}>
            {title}
          </h2>
          <button
            onClick={onClose}
            className="rounded p-1 transition-colors hover:bg-[var(--c-hover)]"
            aria-label="Close"
          >
            <X className="h-4 w-4" style={{ color: 'var(--c-text-muted)' }} />
          </button>
        </div>
        <div className="px-5 py-4">{children}</div>
      </div>
    </div>
  );
}

export function Table({ columns, children }: { columns: string[]; children: ReactNode }) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm border-collapse min-w-[640px]">
        <thead>
          <tr className="border-b" style={{ borderColor: 'var(--c-border)' }}>
            {columns.map((c) => (
              <th
                key={c}
                className="px-4 py-2.5 text-left text-xs font-semibold uppercase tracking-wider whitespace-nowrap"
                style={{ color: 'var(--c-text-muted)' }}
              >
                {c}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>{children}</tbody>
      </table>
    </div>
  );
}

export function Tr({ children }: { children: ReactNode }) {
  return (
    <tr className="border-b last:border-b-0 transition-colors hover:bg-[var(--c-hover)]" style={{ borderColor: 'var(--c-border)' }}>
      {children}
    </tr>
  );
}

export function Td({ children, className = '' }: { children: ReactNode; className?: string }) {
  return (
    <td className={`px-4 py-3 align-middle ${className}`} style={{ color: 'var(--c-text)' }}>
      {children}
    </td>
  );
}

export function KpiCard({
  label,
  value,
  hint,
  tone = 'neutral',
  icon,
}: {
  label: string;
  value: ReactNode;
  hint?: string;
  tone?: keyof typeof TONES;
  icon?: ReactNode;
}) {
  const t = TONES[tone];
  return (
    <Card className="p-5">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <p className="text-xs font-medium uppercase tracking-wider" style={{ color: 'var(--c-text-muted)' }}>
            {label}
          </p>
          <p className="mt-2 text-2xl font-semibold truncate" style={{ color: 'var(--c-text)' }}>
            {value}
          </p>
          {hint && (
            <p className="mt-1 text-xs" style={{ color: 'var(--c-text-muted)' }}>
              {hint}
            </p>
          )}
        </div>
        {icon && (
          <div
            className="shrink-0 rounded-lg border p-2"
            style={{ backgroundColor: t.bg, borderColor: t.border, color: t.fg }}
          >
            {icon}
          </div>
        )}
      </div>
    </Card>
  );
}
