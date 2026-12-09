import { useState, type FormEvent } from 'react';
import { Plus, RefreshCw, UserCog, UserX } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { useFetch, extractBackendError } from '@/hooks/useFetch';
import type { SystemUser, Role } from '@/api/types';
import {
  Card, PageHeader, Table, Tr, Td, Badge, Button, Modal, Field, inputClass,
  Spinner, EmptyState, LoadError, ErrorBanner, SuccessBanner,
} from '@/components/ui';

const ROLES: Role[] = ['ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'];

export default function UsersPage() {
  const { token } = useAuth();
  const { data: users, loading, error, refresh } = useFetch<SystemUser[]>(() => api.users(token), [token]);

  const [actionError, setActionError] = useState<string | null>(null);
  const [actionSuccess, setActionSuccess] = useState<string | null>(null);
  const [creating, setCreating] = useState(false);
  const [busyId, setBusyId] = useState<string | number | null>(null);

  const toggleStatus = async (u: SystemUser) => {
    setBusyId(u.user_id);
    setActionError(null);
    setActionSuccess(null);
    const next = u.account_status === 'ACTIVE' ? 'INACTIVE' : 'ACTIVE';
    try {
      await api.updateUserStatus(token, u.user_id, next);
      setActionSuccess(`User ${u.full_name} set to ${next}.`);
      refresh();
    } catch (err) {
      setActionError(extractBackendError(err));
    } finally {
      setBusyId(null);
    }
  };

  return (
    <div>
      <PageHeader
        title="User & Role Admin"
        subtitle="Create system users across the five roles and toggle ACTIVE / INACTIVE status."
        actions={
          <>
            <button
              onClick={refresh}
              className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
              style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
            >
              <RefreshCw className="h-3.5 w-3.5" /> Refresh
            </button>
            <Button onClick={() => setCreating(true)}>
              <Plus className="h-4 w-4" /> New user
            </Button>
          </>
        }
      />

      <ErrorBanner message={actionError ?? ''} onDismiss={() => setActionError(null)} />
      <SuccessBanner message={actionSuccess ?? ''} onDismiss={() => setActionSuccess(null)} />

      <Card>
        {loading ? (
          <Spinner label="Loading users..." />
        ) : error && !users ? (
          <LoadError message={error} onRetry={refresh} />
        ) : (users ?? []).length === 0 ? (
          <EmptyState title="No users yet" hint="Create the first system user with the New user button." />
        ) : (
          <Table columns={['ID', 'Username', 'Full name', 'Role', 'Entity ID', 'Status', 'Actions']}>
            {(users ?? []).map((u) => (
              <Tr key={String(u.user_id)}>
                <Td className="font-mono text-xs">{String(u.user_id)}</Td>
                <Td>{u.username ?? '—'}</Td>
                <Td className="font-medium">{u.full_name}</Td>
                <Td><Badge status={u.user_role} tone="info" /></Td>
                <Td className="font-mono text-xs">{u.entity_id != null ? String(u.entity_id) : '—'}</Td>
                <Td><Badge status={u.account_status} /></Td>
                <Td>
                  <Button
                    variant="outline"
                    loading={busyId === u.user_id}
                    onClick={() => void toggleStatus(u)}
                  >
                    {u.account_status === 'ACTIVE' ? (
                      <><UserX className="h-3.5 w-3.5" /> Deactivate</>
                    ) : (
                      <><UserCog className="h-3.5 w-3.5" /> Activate</>
                    )}
                  </Button>
                </Td>
              </Tr>
            ))}
          </Table>
        )}
      </Card>

      {creating && (
        <CreateUserModal
          open
          onClose={() => setCreating(false)}
          onDone={(msg) => {
            setCreating(false);
            setActionSuccess(msg);
            refresh();
          }}
        />
      )}
    </div>
  );
}

function CreateUserModal({
  onClose,
  onDone,
}: {
  open: boolean;
  onClose: () => void;
  onDone: (msg: string) => void;
}) {
  const { token } = useAuth();
  const [form, setForm] = useState({ username: '', full_name: '', password: '', user_role: 'CUSTOMER', entity_id: '' });
  const [saving, setSaving] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);

  const set = (k: keyof typeof form) => (e: { target: { value: string } }) =>
    setForm((f) => ({ ...f, [k]: e.target.value }));

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setFormError(null);
    try {
      await api.createUser(token, {
        username: form.username,
        full_name: form.full_name,
        password: form.password,
        user_role: form.user_role,
        entity_id: form.entity_id || null,
      });
      onDone(`User ${form.full_name} created.`);
    } catch (err) {
      setFormError(extractBackendError(err));
      setSaving(false);
    }
  };

  return (
    <Modal open onClose={onClose} title="Create user">
      <form onSubmit={submit} className="space-y-4">
        <Field label="Username" required>
          <input type="text" required value={form.username} onChange={set('username')} className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }} />
        </Field>
        <Field label="Full name" required>
          <input type="text" required value={form.full_name} onChange={set('full_name')} className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }} />
        </Field>
        <Field label="Password" required>
          <input type="password" required value={form.password} onChange={set('password')} className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }} />
        </Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label="Role" required>
            <select value={form.user_role} onChange={set('user_role')} className={inputClass}
              style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}>
              {ROLES.map((r) => (
                <option key={r} value={r}>{r}</option>
              ))}
            </select>
          </Field>
          <Field label="Entity ID (optional)">
            <input type="text" value={form.entity_id} onChange={set('entity_id')} placeholder="Seller / courier ID" className={inputClass}
              style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }} />
          </Field>
        </div>
        {formError && <ErrorBanner message={formError} onDismiss={() => setFormError(null)} />}
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button type="submit" loading={saving}>Create user</Button>
        </div>
      </form>
    </Modal>
  );
}
