import { useState, type FormEvent } from 'react';
import { Plus, Pencil, Trash2, Star, RefreshCw } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { useFetch, extractBackendError } from '@/hooks/useFetch';
import type { Product } from '@/api/types';
import {
  Card, PageHeader, Table, Tr, Td, Badge, Button, Modal, Field, inputClass,
  Spinner, EmptyState, LoadError, ErrorBanner, SuccessBanner,
} from '@/components/ui';

interface ProductForm {
  name: string;
  category: string;
  price: string;
  stock: string;
}

const EMPTY_FORM: ProductForm = { name: '', category: '', price: '', stock: '' };

export default function CatalogPage() {
  const { token, user } = useAuth();
  const canManage = user?.user_role === 'SELLER' || user?.user_role === 'ADMIN';
  const { data: products, loading, error, refresh } = useFetch<Product[]>(() => api.products(token), [token]);

  const [actionError, setActionError] = useState<string | null>(null);
  const [actionSuccess, setActionSuccess] = useState<string | null>(null);
  const [editing, setEditing] = useState<Product | null>(null);
  const [deleting, setDeleting] = useState<Product | null>(null);
  const [creating, setCreating] = useState(false);
  const [reviewing, setReviewing] = useState<Product | null>(null);

  if (loading) return <Spinner label="Loading catalog..." />;
  if (error && !products) return <LoadError message={error} onRetry={refresh} />;

  const list = products ?? [];

  return (
    <div>
      <PageHeader
        title={canManage ? 'Catalog & CRUD' : 'Browse catalog'}
        subtitle={
          canManage
            ? 'Create, edit and delete products offered by your store.'
            : user?.user_role === 'CUSTOMER'
              ? 'Browse products and leave a 1–5 star review on the products you ordered.'
              : 'Products offered across the marketplace.'
        }
        actions={
          <>
            <button
              onClick={refresh}
              className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
              style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
            >
              <RefreshCw className="h-3.5 w-3.5" /> Refresh
            </button>
            {canManage && (
              <Button onClick={() => setCreating(true)}>
                <Plus className="h-4 w-4" /> New product
              </Button>
            )}
          </>
        }
      />

      <ErrorBanner message={actionError ?? ''} onDismiss={() => setActionError(null)} />
      <SuccessBanner message={actionSuccess ?? ''} onDismiss={() => setActionSuccess(null)} />

      <Card>
        {list.length === 0 ? (
          <EmptyState
            title="No products yet"
            hint={canManage ? 'Create the first product with "New product".' : 'No products have been published yet.'}
          />
        ) : (
          <Table columns={['Product', 'Category', 'Price', 'Stock', 'Seller', 'Status', 'Actions']}>
            {list.map((p) => (
              <Tr key={String(p.product_id)}>
                <Td className="font-medium">{p.name}</Td>
                <Td>{p.category ?? '—'}</Td>
                <Td>{p.price != null ? Number(p.price).toLocaleString() : '—'}</Td>
                <Td>{p.stock ?? '—'}</Td>
                <Td>{p.seller_name ?? p.seller_id ?? '—'}</Td>
                <Td><Badge status={p.status ?? 'ACTIVE'} /></Td>
                <Td>
                  <div className="flex flex-wrap gap-1.5">
                    {canManage && (
                      <>
                        <Button variant="outline" onClick={() => setEditing(p)}>
                          <Pencil className="h-3.5 w-3.5" /> Edit
                        </Button>
                        <Button variant="danger" onClick={() => setDeleting(p)}>
                          <Trash2 className="h-3.5 w-3.5" /> Delete
                        </Button>
                      </>
                    )}
                    {user?.user_role === 'CUSTOMER' && (
                      <Button variant="outline" onClick={() => setReviewing(p)}>
                        <Star className="h-3.5 w-3.5" /> Review
                      </Button>
                    )}
                    {!canManage && user?.user_role !== 'CUSTOMER' && (
                      <span className="text-xs" style={{ color: 'var(--c-text-muted)' }}>View only</span>
                    )}
                  </div>
                </Td>
              </Tr>
            ))}
          </Table>
        )}
      </Card>

      {creating && (
        <ProductModal
          open
          title="New product"
          onClose={() => setCreating(false)}
          onSave={async (body) => {
            try {
              await api.createProduct(token, body);
              setCreating(false);
              setActionSuccess('Product created.');
              refresh();
              return null;
            } catch (err) {
              return extractBackendError(err);
            }
          }}
        />
      )}

      {editing && (
        <ProductModal
          open
          title={`Edit product — ${editing.name}`}
          initial={{
            name: editing.name ?? '',
            category: editing.category ?? '',
            price: editing.price != null ? String(editing.price) : '',
            stock: editing.stock != null ? String(editing.stock) : '',
          }}
          onClose={() => setEditing(null)}
          onSave={async (body) => {
            try {
              await api.updateProduct(token, editing.product_id, body);
              setEditing(null);
              setActionSuccess('Product updated.');
              refresh();
              return null;
            } catch (err) {
              return extractBackendError(err);
            }
          }}
        />
      )}

      {deleting && (
        <Modal open onClose={() => setDeleting(null)} title="Delete product">
          <p className="text-sm" style={{ color: 'var(--c-text)' }}>
            Delete <span className="font-semibold">{deleting.name}</span>? This sends a DELETE request to the backend.
          </p>
          <div className="mt-5 flex justify-end gap-2">
            <Button variant="outline" onClick={() => setDeleting(null)}>Cancel</Button>
            <Button
              variant="danger"
              onClick={async () => {
                try {
                  await api.deleteProduct(token, deleting.product_id);
                  setDeleting(null);
                  setActionSuccess('Product deleted.');
                  refresh();
                } catch (err) {
                  setDeleting(null);
                  setActionError(extractBackendError(err));
                }
              }}
            >
              Delete
            </Button>
          </div>
        </Modal>
      )}

      {reviewing && (
        <ReviewModal
          open
          product={reviewing}
          onClose={() => setReviewing(null)}
          onDone={(msg) => {
            setReviewing(null);
            setActionSuccess(msg);
          }}
          onError={(msg) => {
            setReviewing(null);
            setActionError(msg);
          }}
        />
      )}
    </div>
  );
}

function ProductModal({
  open,
  title,
  initial = EMPTY_FORM,
  onClose,
  onSave,
}: {
  open: boolean;
  title: string;
  initial?: ProductForm;
  onClose: () => void;
  onSave: (body: Record<string, unknown>) => Promise<string | null>;
}) {
  const [form, setForm] = useState<ProductForm>(initial);
  const [saving, setSaving] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);

  const set = (k: keyof ProductForm) => (e: { target: { value: string } }) =>
    setForm((f) => ({ ...f, [k]: e.target.value }));

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setFormError(null);
    const err = await onSave({
      name: form.name,
      category: form.category || undefined,
      price: form.price ? Number(form.price) : undefined,
      stock: form.stock ? Number(form.stock) : undefined,
    });
    setSaving(false);
    if (err) setFormError(err);
  };

  return (
    <Modal open={open} onClose={onClose} title={title}>
      <form onSubmit={submit} className="space-y-4">
        <Field label="Product name" required>
          <input type="text" required value={form.name} onChange={set('name')} className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }} />
        </Field>
        <Field label="Category">
          <input type="text" value={form.category} onChange={set('category')} className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }} />
        </Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label="Price">
            <input type="number" min={0} step="0.01" value={form.price} onChange={set('price')} className={inputClass}
              style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }} />
          </Field>
          <Field label="Stock">
            <input type="number" min={0} value={form.stock} onChange={set('stock')} className={inputClass}
              style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }} />
          </Field>
        </div>
        {formError && <ErrorBanner message={formError} onDismiss={() => setFormError(null)} />}
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button type="submit" loading={saving}>Save product</Button>
        </div>
      </form>
    </Modal>
  );
}

function ReviewModal({
  product,
  onClose,
  onDone,
  onError,
}: {
  open: boolean;
  product: Product;
  onClose: () => void;
  onDone: (msg: string) => void;
  onError: (msg: string) => void;
}) {
  const { token } = useAuth();
  const [rating, setRating] = useState(5);
  const [comment, setComment] = useState('');
  const [saving, setSaving] = useState(false);

  return (
    <Modal open onClose={onClose} title={`Review — ${product.name}`}>
      <form
        className="space-y-4"
        onSubmit={async (e) => {
          e.preventDefault();
          setSaving(true);
          try {
            await api.submitReview(token, { product_id: product.product_id, rating, comment: comment || undefined });
            onDone('Review submitted.');
          } catch (err) {
            onError(extractBackendError(err));
          } finally {
            setSaving(false);
          }
        }}
      >
        <div>
          <span className="block text-sm font-medium mb-1.5" style={{ color: 'var(--c-text)' }}>Rating</span>
          <div className="flex gap-1">
            {[1, 2, 3, 4, 5].map((n) => (
              <button
                key={n}
                type="button"
                onClick={() => setRating(n)}
                aria-label={`${n} star${n > 1 ? 's' : ''}`}
                className="p-0.5 transition-transform hover:scale-110"
              >
                <Star
                  className="h-7 w-7"
                  style={{ color: n <= rating ? '#F59E0B' : 'var(--c-border)' }}
                  fill={n <= rating ? '#F59E0B' : 'none'}
                />
              </button>
            ))}
          </div>
        </div>
        <Field label="Comment (optional)">
          <textarea
            rows={3}
            value={comment}
            onChange={(e) => setComment(e.target.value)}
            className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
          />
        </Field>
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button type="submit" loading={saving}>Submit review</Button>
        </div>
      </form>
    </Modal>
  );
}
