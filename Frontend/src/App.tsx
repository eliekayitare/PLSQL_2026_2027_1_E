import { useEffect, useState } from 'react';
import { useAuth } from '@/context/AuthContext';
import { AppShell, useVisibleNav } from '@/components/AppShell';
import LoginPage from '@/pages/LoginPage';
import OverviewPage from '@/pages/OverviewPage';
import OrdersPage from '@/pages/OrdersPage';
import CatalogPage from '@/pages/CatalogPage';
import SlaLedgerPage from '@/pages/SlaLedgerPage';
import EtlPage from '@/pages/EtlPage';
import AuditPage from '@/pages/AuditPage';
import AnalyticsPage from '@/pages/AnalyticsPage';
import ChatPage from '@/pages/ChatPage';
import UsersPage from '@/pages/UsersPage';

const PAGES: Record<string, () => JSX.Element> = {
  overview: OverviewPage,
  orders: OrdersPage,
  catalog: CatalogPage,
  sla: SlaLedgerPage,
  etl: EtlPage,
  audit: AuditPage,
  analytics: AnalyticsPage,
  chat: ChatPage,
  users: UsersPage,
};

function Shell() {
  const nav = useVisibleNav();
  const [active, setActive] = useState('');

  useEffect(() => {
    if (nav.length && !nav.some((n) => n.key === active)) {
      setActive(nav[0].key);
    }
  }, [nav, active]);

  if (!active) return null;

  const Page = PAGES[active] ?? OverviewPage;
  return (
    <AppShell active={active} onNavigate={setActive}>
      <Page />
    </AppShell>
  );
}

export default function App() {
  const { user } = useAuth();
  return user ? <Shell /> : <LoginPage />;
}
