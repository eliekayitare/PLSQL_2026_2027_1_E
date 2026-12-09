import { RefreshCw } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { useFetch } from '@/hooks/useFetch';
import type { Analytics, AnalyticsSeries } from '@/api/types';
import { Card, PageHeader, Spinner, EmptyState, LoadError, Table, Tr, Td } from '@/components/ui';

function toPairs(s: AnalyticsSeries): { label: string; value: number }[] {
  const labels = (s.labels ?? s.data ?? []) as unknown[];
  if (Array.isArray(s.data) && !s.values) {
    const rows = (s.data as unknown[])
      .map((d) => (typeof d === 'object' && d !== null ? (d as Record<string, unknown>) : null))
      .filter(Boolean) as Record<string, unknown>[];
    if (rows.length && 'label' in rows[0]) {
      return rows.map((r) => ({ label: String(r.label), value: Number(r.value ?? 0) }));
    }
  }
  const values = (s.values ?? []) as unknown[];
  return labels.map((l, i) => ({ label: String(l), value: Number(values[i] ?? 0) }));
}

function BarChart({ title, pairs }: { title: string; pairs: { label: string; value: number }[] }) {
  const max = Math.max(...pairs.map((p) => p.value), 1);
  return (
    <Card className="p-5">
      <h3 className="text-sm font-semibold mb-4" style={{ color: 'var(--c-text)' }}>{title}</h3>
      <div className="space-y-2.5">
        {pairs.map((p, i) => (
          <div key={`${p.label}-${i}`} className="flex items-center gap-3">
            <span className="w-28 shrink-0 truncate text-xs" style={{ color: 'var(--c-text-muted)' }}>{p.label}</span>
            <div className="flex-1 h-5 rounded overflow-hidden" style={{ backgroundColor: 'var(--c-primary-soft)' }}>
              <div
                className="h-full rounded transition-all"
                style={{ width: `${Math.max((p.value / max) * 100, 2)}%`, backgroundColor: 'var(--c-primary)' }}
              />
            </div>
            <span className="w-14 text-right text-xs font-mono" style={{ color: 'var(--c-text)' }}>{p.value.toLocaleString()}</span>
          </div>
        ))}
      </div>
    </Card>
  );
}

export default function AnalyticsPage() {
  const { token } = useAuth();
  const { data, loading, error, refresh } = useFetch<Analytics>(() => api.analytics(token), [token]);

  if (loading) return <Spinner label="Loading analytics..." />;
  if (error) return <LoadError message={error} onRetry={refresh} />;

  const series = data?.series ?? [];
  const findings = data?.findings ?? [];
  const models = data?.models ?? data?.metrics ?? [];

  if (!data || (!series.length && !findings.length && !models.length)) {
    return (
      <div>
        <PageHeader title="Analytics & Predictions" subtitle="Backend-computed analytics, key findings and model comparison." />
        <Card><EmptyState title="No analytics available yet" hint="The backend has not returned any analytics series, findings or model metrics." /></Card>
      </div>
    );
  }

  return (
    <div>
      <PageHeader
        title="Analytics & Predictions"
        subtitle="Backend-computed analytics, key findings and model comparison."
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

      {series.length > 0 && (
        <div className="grid gap-4 lg:grid-cols-2 mb-6">
          {series.map((s, i) => {
            const pairs = toPairs(s);
            return pairs.length ? <BarChart key={s.name ?? i} title={s.name ?? `Series ${i + 1}`} pairs={pairs} /> : null;
          })}
        </div>
      )}

      {findings.length > 0 && (
        <Card className="p-5 mb-6">
          <h3 className="text-sm font-semibold mb-3" style={{ color: 'var(--c-text)' }}>Key findings</h3>
          <ul className="space-y-2">
            {findings.map((f, i) => (
              <li key={i} className="flex gap-2.5 text-sm" style={{ color: 'var(--c-text)' }}>
                <span className="mt-1.5 h-1.5 w-1.5 shrink-0 rounded-full" style={{ backgroundColor: 'var(--c-primary)' }} />
                {f}
              </li>
            ))}
          </ul>
        </Card>
      )}

      {models.length > 0 && (
        <Card>
          <div className="px-5 py-4 border-b">
            <h3 className="text-sm font-semibold" style={{ color: 'var(--c-text)' }}>Model comparison</h3>
          </div>
          <Table columns={Object.keys(models[0]).map((k) => k.replace(/_/g, ' '))}>
            {models.map((m, i) => (
              <Tr key={i}>
                {Object.keys(models[0]).map((k) => (
                  <Td key={k} className="font-mono text-xs">{String(m[k] ?? '—')}</Td>
                ))}
              </Tr>
            ))}
          </Table>
        </Card>
      )}
    </div>
  );
}
