import { useState } from 'react';
import { RefreshCw, Database } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { useFetch, extractBackendError } from '@/hooks/useFetch';
import type { EtlRejection } from '@/api/types';
import {
  Card, PageHeader, Table, Tr, Td, Badge, Button,
  Spinner, EmptyState, LoadError, ErrorBanner, SuccessBanner,
} from '@/components/ui';

function fmt(v?: string | null): string {
  if (!v) return '—';
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? String(v) : d.toLocaleString();
}

export default function EtlPage() {
  const { token } = useAuth();
  const { data: rejections, loading, error, refresh } = useFetch<EtlRejection[]>(
    () => api.etlRejections(token),
    [token]
  );

  const [running, setRunning] = useState(false);
  const [runError, setRunError] = useState<string | null>(null);
  const [runSuccess, setRunSuccess] = useState<string | null>(null);

  const runEtl = async () => {
    setRunning(true);
    setRunError(null);
    setRunSuccess(null);
    try {
      await api.runEtl(token);
      setRunSuccess('Staging ETL cleaning finished. Refreshing rejected rows.');
      refresh();
    } catch (err) {
      setRunError(extractBackendError(err));
    } finally {
      setRunning(false);
    }
  };

  return (
    <div>
      <PageHeader
        title="Data ETL & Rejections"
        subtitle="Run staging data cleaning and inspect quarantined bad rows with their rejection reasons."
        actions={
          <>
            <button
              onClick={refresh}
              className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
              style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
            >
              <RefreshCw className="h-3.5 w-3.5" /> Refresh
            </button>
            <Button onClick={() => void runEtl()} loading={running}>
              <Database className="h-4 w-4" /> Run staging ETL
            </Button>
          </>
        }
      />

      <ErrorBanner message={runError ?? ''} onDismiss={() => setRunError(null)} />
      <SuccessBanner message={runSuccess ?? ''} onDismiss={() => setRunSuccess(null)} />

      <Card>
        {loading ? (
          <Spinner label="Loading rejected rows..." />
        ) : error && !rejections ? (
          <LoadError message={error} onRetry={refresh} />
        ) : (rejections ?? []).length === 0 ? (
          <EmptyState
            title="No quarantined rows"
            hint="Rows rejected during staging ETL cleaning (with reasons) will appear here after a run."
          />
        ) : (
          <Table columns={['ID', 'Source', 'Row reference', 'Rejection reason', 'Raw data', 'Date']}>
            {(rejections ?? []).map((r) => (
              <Tr key={String(r.rejection_id)}>
                <Td className="font-mono text-xs">{String(r.rejection_id)}</Td>
                <Td>{r.source_table ?? '—'}</Td>
                <Td className="font-mono text-xs">{r.row_ref ?? '—'}</Td>
                <Td className="max-w-[280px]"><Badge status={r.reason} tone="danger" />{r.reason ? <span className="ml-2 text-xs" style={{ color: 'var(--c-text-muted)' }}>{r.reason}</span> : null}</Td>
                <Td className="max-w-[220px] truncate font-mono text-xs" >
                  {r.raw_data != null ? JSON.stringify(r.raw_data) : '—'}
                </Td>
                <Td className="whitespace-nowrap text-xs">{fmt(r.created_at)}</Td>
              </Tr>
            ))}
          </Table>
        )}
      </Card>
    </div>
  );
}
