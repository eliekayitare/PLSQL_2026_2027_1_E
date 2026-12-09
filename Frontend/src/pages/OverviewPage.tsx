import { Package, Clock, Gavel, TicketPercent, AlertTriangle, ShoppingCart } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { useFetch } from '@/hooks/useFetch';
import { Card, KpiCard, PageHeader, Spinner, EmptyState, LoadError } from '@/components/ui';

interface OverviewData {
  total_orders?: number;
  orders?: number;
  late_orders?: number;
  late_rate?: number | string;
  delayed_orders?: number;
  strikes?: number;
  total_strikes?: number;
  fines?: number;
  total_fines?: number;
  vouchers?: number;
  buyer_vouchers?: number;
  at_risk?: number;
  delay_risk_warnings?: number;
  [key: string]: unknown;
}

function num(v: unknown): string {
  if (v == null) return '—';
  if (typeof v === 'number') return v.toLocaleString();
  return String(v);
}

export default function OverviewPage() {
  const { token, user } = useAuth();
  const { data, loading, error, refresh } = useFetch<OverviewData>(() => api.overview(token), [token, user?.user_id]);

  const roleHint: Record<string, string> = {
    ADMIN: 'System-wide delivery performance and penalty activity.',
    OFFICER: 'Delivery SLA operations across all sellers and couriers.',
    SELLER: 'Your orders, delay performance and penalty standing.',
    COURIER: 'Shipments assigned to you for pickup and delivery.',
    CUSTOMER: 'Your orders, delivery status and delay vouchers.',
  };

  return (
    <div>
      <PageHeader
        title={`Overview`}
        subtitle={user ? roleHint[user.user_role] : undefined}
        actions={
          <button
            onClick={refresh}
            className="rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
            style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
          >
            Refresh
          </button>
        }
      />

      {loading && <Spinner label="Loading overview..." />}
      {!loading && error && <LoadError message={error} onRetry={refresh} />}
      {!loading && !error && (!data || Object.keys(data).length === 0) && (
        <Card>
          <EmptyState
            title="No overview data yet"
            hint="The backend has no metrics to report. Once orders and shipments exist, KPIs will appear here."
          />
        </Card>
      )}

      {!loading && !error && data && Object.keys(data).length > 0 && (
        <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
          <KpiCard
            label="Orders"
            value={num(data.total_orders ?? data.orders)}
            hint="Total orders in scope"
            tone="info"
            icon={<ShoppingCart className="h-4 w-4" />}
          />
          <KpiCard
            label="Late rate"
            value={data.late_rate != null ? (typeof data.late_rate === 'number' ? `${data.late_rate}%` : String(data.late_rate)) : '—'}
            hint={`${num(data.late_orders ?? data.delayed_orders)} late orders`}
            tone="warning"
            icon={<Clock className="h-4 w-4" />}
          />
          <KpiCard
            label="Strikes / fines"
            value={`${num(data.total_strikes ?? data.strikes)} / ${num(data.total_fines ?? data.fines)}`}
            hint="Seller penalties issued"
            tone="danger"
            icon={<Gavel className="h-4 w-4" />}
          />
          <KpiCard
            label="Buyer vouchers"
            value={num(data.buyer_vouchers ?? data.vouchers)}
            hint="Delay compensation issued"
            tone="success"
            icon={<TicketPercent className="h-4 w-4" />}
          />
          <KpiCard
            label="Delay risk warnings"
            value={num(data.delay_risk_warnings ?? data.at_risk)}
            hint="Shipments at risk of missing SLA"
            tone="warning"
            icon={<AlertTriangle className="h-4 w-4" />}
          />
          <KpiCard
            label="Your role"
            value={user?.user_role ?? '—'}
            hint={user?.account_status === 'ACTIVE' ? 'Account active' : 'Account status'}
            tone="neutral"
            icon={<Package className="h-4 w-4" />}
          />
        </div>
      )}
    </div>
  );
}
