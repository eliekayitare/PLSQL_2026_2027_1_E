import { useState } from 'react';
import { RefreshCw, Banknote, ShieldCheck } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { useFetch, extractBackendError } from '@/hooks/useFetch';
import type { LedgerEntry } from '@/api/types';
import {
  Card, PageHeader, Table, Tr, Td, Badge, Button, Field, inputClass,
  Spinner, EmptyState, LoadError, ErrorBanner, SuccessBanner,
} from '@/components/ui';

function fmt(v?: string | null): string {
  if (!v) return '—';
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? String(v) : d.toLocaleString();
}

export default function SlaLedgerPage() {
  const { token, user } = useAuth();
  const role = user?.user_role;
  const { data: entries, loading, error, refresh } = useFetch<LedgerEntry[]>(() => api.slaLedger(token), [token]);

  const [actionError, setActionError] = useState<string | null>(null);
  const [actionSuccess, setActionSuccess] = useState<string | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [withdrawTarget, setWithdrawTarget] = useState<string>('');

  const suspended = entries?.find((e) => (e.type ?? '').toUpperCase().includes('SUSPENSION'));

  const doAction = async (key: string, label: string, fn: () => Promise<unknown>) => {
    setBusy(key);
    setActionError(null);
    setActionSuccess(null);
    try {
      await fn();
      setActionSuccess(label);
      refresh();
    } catch (err) {
      setActionError(extractBackendError(err));
    } finally {
      setBusy(null);
    }
  };

  return (
    <div>
      <PageHeader
        title="SLA Strikes, Fines & Vouchers"
        subtitle="Seller penalty ledger: strikes toward 5-strike suspension, fines, and buyer delay vouchers."
        actions={
          <button
            onClick={refresh}
            className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
            style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
          >
            <RefreshCw className="h-3.5 w-3.5" /> Refresh
          </button>
        }
      />

      <ErrorBanner message={actionError ?? ''} onDismiss={() => setActionError(null)} />
      <SuccessBanner message={actionSuccess ?? ''} onDismiss={() => setActionSuccess(null)} />

      {suspended && (
        <div
          className="mb-4 rounded-lg border px-4 py-3 text-sm"
          style={{ backgroundColor: 'rgba(220,38,38,0.07)', borderColor: 'rgba(220,38,38,0.35)', color: '#B91C1C' }}
        >
          <span className="font-semibold">5-strike suspension reached</span> — seller account is suspended.
          {role === 'ADMIN' && ' Use the reinstate action below after resolving pending fines.'}
        </div>
      )}

      {role === 'SELLER' && (
        <Card className="p-5 mb-6">
          <div className="flex flex-wrap items-end gap-3">
            <Field label="Seller ID for payout withdrawal">
              <input
                type="text"
                value={withdrawTarget}
                onChange={(e) => setWithdrawTarget(e.target.value)}
                placeholder={user?.entity_id != null ? String(user.entity_id) : 'e.g. 7'}
                className={inputClass}
                style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
              />
            </Field>
            <Button
              loading={busy === 'withdraw'}
              disabled={!withdrawTarget.trim() && (user?.entity_id == null || String(user.entity_id).trim() === '')}
              onClick={() =>
                void doAction(
                  'withdraw',
                  'Payout withdrawal requested.',
                  () => api.withdraw(token, withdrawTarget.trim() || String(user?.entity_id ?? '').trim())
                )
              }
            >
              <Banknote className="h-4 w-4" /> Request withdrawal
            </Button>
          </div>
        </Card>
      )}

      {role === 'ADMIN' && (
        <Card className="p-5 mb-6">
          <div className="flex flex-wrap items-end gap-3">
            <Field label="Seller ID to reinstate">
              <input
                type="text"
                value={withdrawTarget}
                onChange={(e) => setWithdrawTarget(e.target.value)}
                placeholder="e.g. 7"
                className={inputClass}
                style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
              />
            </Field>
            <Button
              loading={busy === 'reinstate'}
              disabled={!withdrawTarget.trim()}
              onClick={() =>
                void doAction('reinstate', 'Seller reinstated.', () => api.reinstateSeller(token, withdrawTarget.trim()))
              }
            >
              <ShieldCheck className="h-4 w-4" /> Reinstate seller
            </Button>
          </div>
        </Card>
      )}

      <Card>
        {loading ? (
          <Spinner label="Loading SLA ledger..." />
        ) : error && !entries ? (
          <LoadError message={error} onRetry={refresh} />
        ) : (entries ?? []).length === 0 ? (
          <EmptyState
            title="No penalty ledger entries yet"
            hint="Strikes, fines and buyer vouchers recorded by the backend will be listed here."
          />
        ) : (
          <Table columns={['Type', 'Seller', 'Order', 'Reason', 'Amount', 'Status', 'Date']}>
            {(entries ?? []).map((e, i) => (
              <Tr key={String(e.entry_id ?? i)}>
                <Td><Badge status={e.type} /></Td>
                <Td>{e.seller_name ?? e.seller_id ?? '—'}</Td>
                <Td className="font-mono text-xs">{e.order_id ? `#${String(e.order_id)}` : '—'}</Td>
                <Td className="max-w-[260px]">{e.reason ?? '—'}</Td>
                <Td>{e.amount != null ? Number(e.amount).toLocaleString() : '—'}</Td>
                <Td><Badge status={e.status} /></Td>
                <Td className="whitespace-nowrap text-xs">{fmt(e.created_at)}</Td>
              </Tr>
            ))}
          </Table>
        )}
      </Card>
    </div>
  );
}
