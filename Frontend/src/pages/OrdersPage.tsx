import { useState, type FormEvent } from 'react';
import { Plus, XCircle, PackageCheck, Truck, ClipboardCheck, CheckCircle2, RefreshCw } from 'lucide-react';
import { api } from '@/api/endpoints';
import { useAuth } from '@/context/AuthContext';
import { useFetch, extractBackendError } from '@/hooks/useFetch';
import type { Order, Product } from '@/api/types';
import {
  Card, PageHeader, Table, Tr, Td, Badge, Button, Modal, Field, inputClass,
  Spinner, EmptyState, LoadError, ErrorBanner, SuccessBanner,
} from '@/components/ui';

function fmt(v?: string | null): string {
  if (!v) return '—';
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? String(v) : d.toLocaleString();
}

export default function OrdersPage() {
  const { token, user } = useAuth();
  const role = user?.user_role;
  const { data: orders, loading, error, refresh } = useFetch<Order[]>(() => api.orders(token), [token, role]);

  const [actionError, setActionError] = useState<string | null>(null);
  const [actionSuccess, setActionSuccess] = useState<string | null>(null);
  const [busyOrderId, setBusyOrderId] = useState<string | number | null>(null);

  const [showPlaceOrder, setShowPlaceOrder] = useState(false);
  const [assignTarget, setAssignTarget] = useState<Order | null>(null);

  const runAction = async (
    orderId: number | string,
    label: string,
    fn: () => Promise<unknown>
  ) => {
    setBusyOrderId(orderId);
    setActionError(null);
    setActionSuccess(null);
    try {
      await fn();
      setActionSuccess(label);
      refresh();
    } catch (err) {
      setActionError(extractBackendError(err));
    } finally {
      setBusyOrderId(null);
    }
  };

  if (loading) return <Spinner label="Loading orders..." />;
  if (error && !orders) return <LoadError message={error} onRetry={refresh} />;

  const orderList = orders ?? [];

  return (
    <div>
      <PageHeader
        title="Orders & Shipments"
        subtitle="Live shipment tracking with role-appropriate actions."
        actions={
          <>
            <button
              onClick={refresh}
              className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm font-medium transition-colors hover:bg-[var(--c-hover)]"
              style={{ borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
            >
              <RefreshCw className="h-3.5 w-3.5" /> Refresh
            </button>
            {role === 'CUSTOMER' && (
              <Button onClick={() => setShowPlaceOrder(true)}>
                <Plus className="h-4 w-4" /> Place order
              </Button>
            )}
          </>
        }
      />

      <ErrorBanner message={actionError ?? ''} onDismiss={() => setActionError(null)} />
      <SuccessBanner message={actionSuccess ?? ''} onDismiss={() => setActionSuccess(null)} />

      <Card>
        {orderList.length === 0 ? (
          <EmptyState
            title="No orders yet"
            hint={
              role === 'CUSTOMER'
                ? 'You have not placed any orders. Use "Place order" to create the first one.'
                : 'No orders found in the backend yet. Placed orders will appear here.'
            }
          />
        ) : (
          <Table columns={['Order', 'Customer', 'Seller', 'Product', 'Status', 'Promised', 'Delivered', 'Actions']}>
            {orderList.map((o) => (
              <Tr key={String(o.order_id)}>
                <Td className="font-mono text-xs">#{String(o.order_id)}</Td>
                <Td>{o.customer_name ?? o.customer_id ?? '—'}</Td>
                <Td>{o.seller_name ?? o.seller_id ?? '—'}</Td>
                <Td className="max-w-[180px] truncate">{o.product_name ?? '—'}</Td>
                <Td><Badge status={o.shipment_status ?? o.status} /></Td>
                <Td className="whitespace-nowrap text-xs">{fmt(o.promised_at)}</Td>
                <Td className="whitespace-nowrap text-xs">{fmt(o.delivered_at)}</Td>
                <Td>
                  <div className="flex flex-wrap gap-1.5">
                    {role === 'CUSTOMER' && (
                      <Button
                        variant="outline"
                        loading={busyOrderId === o.order_id}
                        onClick={() =>
                          void runAction(o.order_id, `Order #${o.order_id} cancelled.`, () =>
                            api.cancelOrder(token, o.order_id)
                          )
                        }
                      >
                        <XCircle className="h-3.5 w-3.5" /> Cancel
                      </Button>
                    )}
                    {role === 'SELLER' && (
                      <Button
                        variant="outline"
                        loading={busyOrderId === o.order_id}
                        onClick={() =>
                          void runAction(o.order_id, `Order #${o.order_id} marked packed/ready.`, () =>
                            api.packShipment(token, o.order_id)
                          )
                        }
                      >
                        <PackageCheck className="h-3.5 w-3.5" /> Mark packed
                      </Button>
                    )}
                    {role === 'OFFICER' && (
                      <Button variant="outline" onClick={() => setAssignTarget(o)}>
                        <Truck className="h-3.5 w-3.5" /> Assign courier
                      </Button>
                    )}
                    {role === 'COURIER' && (
                      <>
                        <Button
                          variant="outline"
                          loading={busyOrderId === o.order_id}
                          onClick={() =>
                            void runAction(o.order_id, `Pickup confirmed for order #${o.order_id}.`, () =>
                              api.pickupShipment(token, o.order_id)
                            )
                          }
                        >
                          <ClipboardCheck className="h-3.5 w-3.5" /> Confirm pickup
                        </Button>
                        <Button
                          variant="outline"
                          loading={busyOrderId === o.order_id}
                          onClick={() =>
                            void runAction(o.order_id, `Delivery recorded for order #${o.order_id}.`, () =>
                              api.deliverShipment(token, o.order_id)
                            )
                          }
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" /> Record delivery
                        </Button>
                      </>
                    )}
                    {role === 'ADMIN' && <span className="text-xs" style={{ color: 'var(--c-text-muted)' }}>View only</span>}
                  </div>
                </Td>
              </Tr>
            ))}
          </Table>
        )}
      </Card>

      {showPlaceOrder && (
        <PlaceOrderModal
          open={showPlaceOrder}
          onClose={() => setShowPlaceOrder(false)}
          onDone={(msg) => {
            setShowPlaceOrder(false);
            setActionSuccess(msg);
            refresh();
          }}
          onError={setActionError}
        />
      )}

      {assignTarget && (
        <AssignCourierModal
          open
          order={assignTarget}
          onClose={() => setAssignTarget(null)}
          onDone={(msg) => {
            setAssignTarget(null);
            setActionSuccess(msg);
            refresh();
          }}
          onError={setActionError}
        />
      )}
    </div>
  );
}

function PlaceOrderModal({
  open,
  onClose,
  onDone,
  onError,
}: {
  open: boolean;
  onClose: () => void;
  onDone: (msg: string) => void;
  onError: (msg: string) => void;
}) {
  const { token } = useAuth();
  const { data: products } = useFetch<Product[]>(() => api.products(token), [token]);
  const [productId, setProductId] = useState('');
  const [quantity, setQuantity] = useState('1');
  const [saving, setSaving] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setFormError(null);
    try {
      await api.placeOrder(token, { product_id: productId, quantity: Number(quantity) });
      onDone('Order placed.');
    } catch (err) {
      onError(extractBackendError(err));
      onClose();
    } finally {
      setSaving(false);
    }
  };

  return (
    <Modal open={open} onClose={onClose} title="Place order">
      <form onSubmit={submit} className="space-y-4">
        <Field label="Product" required>
          <select
            required
            value={productId}
            onChange={(e) => setProductId(e.target.value)}
            className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
          >
            <option value="">Select a product</option>
            {(products ?? []).map((p) => (
              <option key={String(p.product_id)} value={String(p.product_id)}>
                {p.name}{p.price != null ? ` — ${p.price}` : ''}
              </option>
            ))}
          </select>
        </Field>
        <Field label="Quantity" required>
          <input
            type="number"
            min={1}
            required
            value={quantity}
            onChange={(e) => setQuantity(e.target.value)}
            className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
          />
        </Field>
        {formError && <ErrorBanner message={formError} />}
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button type="submit" loading={saving}>Place order</Button>
        </div>
      </form>
    </Modal>
  );
}

function AssignCourierModal({
  order,
  onClose,
  onDone,
  onError,
}: {
  open: boolean;
  order: Order;
  onClose: () => void;
  onDone: (msg: string) => void;
  onError: (msg: string) => void;
}) {
  const { token } = useAuth();
  const [courierId, setCourierId] = useState('');
  const [vehicleType, setVehicleType] = useState('');
  const [saving, setSaving] = useState(false);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      await api.assignCourier(token, order.order_id, { courier_id: courierId, vehicle_type: vehicleType });
      onDone(`Courier assigned to order #${order.order_id}.`);
    } catch (err) {
      onError(extractBackendError(err));
      onClose();
    } finally {
      setSaving(false);
    }
  };

  return (
    <Modal open onClose={onClose} title={`Assign courier — order #${order.order_id}`}>
      <form onSubmit={submit} className="space-y-4">
        <Field label="Courier ID" required>
          <input
            type="text"
            required
            value={courierId}
            onChange={(e) => setCourierId(e.target.value)}
            placeholder="e.g. 12"
            className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
          />
        </Field>
        <Field label="Vehicle type" required>
          <input
            type="text"
            required
            value={vehicleType}
            onChange={(e) => setVehicleType(e.target.value)}
            placeholder="e.g. motorcycle, van, truck"
            className={inputClass}
            style={{ backgroundColor: 'var(--c-card)', borderColor: 'var(--c-border)', color: 'var(--c-text)' }}
          />
        </Field>
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button type="submit" loading={saving}>Assign courier</Button>
        </div>
      </form>
    </Modal>
  );
}
