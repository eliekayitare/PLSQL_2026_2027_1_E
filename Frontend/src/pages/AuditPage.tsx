import { useState } from 'react';
import { RefreshCw, Search } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { useFetch } from '@/hooks/useFetch';
import type { AuditEntry } from '@/api/types';
import {
  Card, PageHeader, Table, Tr, Td, Badge, inputClass, Spinner, EmptyState, LoadError,
} from '@/components/ui';

function fmt(v?: string | null): string {
  if (!v) return '—';
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? String(v) : d.toLocaleString();
}

function renderValue(v: unknown): string {
  if (v == null) return '—';
  if (typeof v === 'string') return v;
  return JSON.stringify(v);
}

export default function AuditPage() {
  const { token } = useAuth();
  const [filter, setFilter] = useState('');
  const { data: entries, loading, error, refresh } = useFetch<AuditEntry[]>(
    () => api.auditHistory(token),
    [token]
  );

  const list = entries ?? [];
  const q = filter.trim().toLowerCase();
  const filtered = q
    ? list.filter((e) =>
        [e.table_name, e.record_id, e.action, e.actor, e.performed_at]
          .map((f) => String(f ?? '').toLowerCase())
          .some((s) => s.includes(q))
      )
    : list;

  return (
    <div>
      <PageHeader
        title="Audit History"
        subtitle="System change log: table, record, action, actor, timestamp and old/new values."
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

      <div className="mb-4 relative max-w-sm">
        <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2" style={{ color: 'var(--c-text-muted)' }} />
        <input
          type="text"
          value={filter}
          onChange={(e) => setFilter(e.target.value)}
          placeholder="Filter by table, action, actor..."
          className={`${inputClass} pl-9`}
          style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
        />
      </div>

      <Card>
        {loading ? (
          <Spinner label="Loading audit history..." />
        ) : error && !entries ? (
          <LoadError message={error} onRetry={refresh} />
        ) : filtered.length === 0 ? (
          <EmptyState
            title={q ? 'No entries match your filter' : 'No audit entries yet'}
            hint={q ? 'Try a different search term.' : 'Changes recorded by the backend will appear here.'}
          />
        ) : (
          <Table columns={['Table', 'Record', 'Action', 'Actor', 'Timestamp', 'Old value', 'New value']}>
            {filtered.map((e) => (
              <Tr key={String(e.audit_id)}>
                <Td className="font-medium">{e.table_name ?? '—'}</Td>
                <Td className="font-mono text-xs">{String(e.record_id ?? '—')}</Td>
                <Td><Badge status={e.action} /></Td>
                <Td>{e.actor ?? '—'}</Td>
                <Td className="whitespace-nowrap text-xs">{fmt(e.performed_at)}</Td>
                <Td className="max-w-[220px] truncate font-mono text-xs" >{renderValue(e.old_value)}</Td>
                <Td className="max-w-[220px] truncate font-mono text-xs">{renderValue(e.new_value)}</Td>
              </Tr>
            ))}
          </Table>
        )}
      </Card>
    </div>
  );
}
