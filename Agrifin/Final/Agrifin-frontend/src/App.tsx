import { useCallback, useEffect, useMemo, useState, type FormEvent } from 'react'
import {
  Activity,
  ArrowDownToLine,
  ArrowRight,
  BadgeCheck,
  BarChart3,
  Check,
  CircleHelp,
  ClipboardCheck,
  Coins,
  Database,
  FileText,
  HandCoins,
  Leaf,
  LogOut,
  Menu,
  MessageCircle,
  Moon,
  Search,
  ShieldCheck,
  ShoppingBag,
  SlidersHorizontal,
  Sprout,
  Sun,
  TrendingUp,
  Users,
  Wheat,
  X,
} from 'lucide-react'
import type { LucideIcon } from 'lucide-react'
import {
  ApiError,
  initializeSession,
  request,
  signIn,
  signOut,
} from './api'
import type { Principal } from './api'

type Amount = string | number | null | undefined
type Screen =
  | 'dashboard'
  | 'markets'
  | 'analytics'
  | 'harvests'
  | 'loans'
  | 'queue'
  | 'disburse'
  | 'people'
  | 'policies'
  | 'repayments'
  | 'reports'
  | 'assistant'

interface Harvest {
  harvest_id: number
  commodity_name: string
  harvest_date: string
  season_code?: string
  quantity_kg: Amount
  listing_price: Amount
  wfp_benchmark_price: Amount
  verification_status?: string
  deviation_flag?: string
  farmer_name?: string
  sold_quantity_kg?: Amount
  remaining_quantity_kg?: Amount
  gross_sales_rwf?: Amount
}

interface HarvestSale {
  sale_id: number
  harvest_id: number
  commodity_name: string
  quantity_kg: Amount
  price_per_kg: Amount
  gross_amount_rwf: Amount
  sold_at: string
}

interface CropPerformance {
  commodity_name: string
  harvest_count: Amount
  harvested_quantity_kg: Amount
  sold_quantity_kg: Amount
  remaining_quantity_kg: Amount
  gross_sales_rwf: Amount
  realized_price_per_kg: Amount
}

interface SeasonPerformance {
  season_code: string
  season_start_date: string
  season_end_date: string
  harvest_count: Amount
  harvested_quantity_kg: Amount
  sold_quantity_kg: Amount
  remaining_quantity_kg: Amount
  gross_sales_rwf: Amount
}

interface Loan {
  loan_id: number
  farmer_id?: number
  farmer_name?: string
  amount: Amount
  interest_rate: Amount
  status?: string
  applied_at?: string
  approved_at?: string
  disbursed_at?: string
  repayment_term_months?: number
  loan_purpose?: string
  target_commodity_name?: string
}

interface CreditProfile {
  credit_score: Amount
  recommended_interest_rate_pct: Amount
  on_time_installments: Amount
  late_installments: Amount
  defaulted_installments: Amount
}

interface RepaymentInstallment {
  loan_id: number
  installment_number: number
  due_date: string
  expected_amount: Amount
  amount_paid: Amount
  outstanding_amount: Amount
  installment_status: string
}

interface FarmerDashboard {
  active_loan_count: Amount
  active_loan_amount: Amount
  total_repaid: Amount
  max_loan: Amount
  sales_summary: {
    sold_quantity_kg: Amount
    gross_sales_rwf: Amount
    remaining_quantity_kg: Amount
  }
  crop_performance?: CropPerformance[]
  season_performance?: SeasonPerformance[]
  credit_profile?: CreditProfile
  repayment_schedule?: RepaymentInstallment[]
  recent_harvests: Harvest[]
  recent_loans: Loan[]
  recent_repayments: {
    loan_id: number
    amount_paid: Amount
    payment_date: string
  }[]
}

interface OfficerDashboard {
  loan_summary: { pending_loan_count: Amount; pending_loan_amount: Amount }
  pending_loans: Loan[]
  approved_loans: Loan[]
  pending_harvests: Harvest[]
  flagged_harvests: Harvest[]
}

interface AdminDashboard {
  totals: Record<string, Amount>
  role_counts: { role_name: string; active_user_count: Amount }[]
  objects: { object_name: string; object_type: string; status: string }[]
  errors: { name: string; line: number; text: string }[]
  recent_audit: {
    audit_id: number
    table_name: string
    action: string
    changed_by: string
    changed_at: string
  }[]
  missing_or_invalid_objects: string[]
}

interface Analytics {
  monthly_prices: {
    month_label: string
    median_price_rwf: Amount
    average_price_rwf: Amount
    observation_count: Amount
  }[]
  district_potato_comparison: {
    month_label: string
    district_name: string
    median_price_rwf: Amount
    observation_count: Amount
  }[]
  province_prices: {
    province_name: string
    median_price_rwf: Amount
    average_price_rwf: Amount
  }[]
  outlier_summary: {
    flag_reason: string
    flagged_rows: Amount
  }[]
  recent_price_deviations: {
    deviation_count: Amount
    latest_attempted_at: string | null
  }
}

interface DistrictLoanPortfolio {
  district_id: number
  district_name: string
  loan_count: Amount
  approved_principal_rwf: Amount
  outstanding_balance_rwf: Amount
  defaulted_loan_count: Amount
  disbursed_loan_default_rate_pct: Amount
}

interface AnalyticsCommodity {
  commodity_id: number
  commodity_name: string
  unit: string
  observation_count: Amount
}

interface Forecast {
  forecast_month: string
  commodity_name: string
  unit: string
  model_name: string
  predicted_price_rwf: Amount
  holdout_mae_rwf: Amount
}

interface MarketPrice {
  commodity_name: string
  unit: string
  market_name: string
  price_rwf: Amount
  price_date: string
}

interface AdminUser {
  app_user_id: number
  username: string
  farmer_id: number | null
  status: string
  roles: string | null
  created_at: string
}

interface AdminOptions {
  farmers_without_login: {
    farmer_id: number
    name: string
    district_name: string | null
  }[]
  districts: { district_id: number; district_name: string }[]
  commodities: {
    commodity_id: number
    commodity_name: string
    unit: string
    minimum_price_rwf: Amount
    agreed_price_rwf: Amount
    maximum_price_rwf: Amount
    updated_by: string | null
    updated_at: string | null
  }[]
  seasons: { season_code: string; season_start_date: string; season_end_date: string }[]
  credit_risk_policy: {
    base_interest_rate_pct: Amount
    late_payment_premium_pct: Amount
    default_premium_pct: Amount
    maximum_interest_rate_pct: Amount
    grace_period_days: Amount
  }
}

interface HarvestOptions {
  harvests: Harvest[]
  sales: HarvestSale[]
  commodities: {
    commodity_id: number
    commodity_name: string
    unit: string
    wfp_benchmark_price: Amount
    wfp_price_date: string | null
    minimum_price_rwf: Amount
    agreed_price_rwf: Amount
    maximum_price_rwf: Amount
  }[]
  seasons: { season_code: string; season_start_date: string; season_end_date: string }[]
}

interface DisbursedLoan {
  loan_id: number
  farmer_name: string
  amount: Amount
}

interface DashboardResponse<T> {
  principal: Principal
  dashboard: T
}

const navigation: {
  key: Screen
  label: string
  icon: LucideIcon
  roles?: string[]
}[] = [
  { key: 'dashboard', label: 'Overview', icon: Activity },
  { key: 'markets', label: 'Markets & forecasts', icon: TrendingUp },
  { key: 'analytics', label: 'Insights & analytics', icon: BarChart3 },
  { key: 'harvests', label: 'My harvests', icon: Wheat, roles: ['FARMER'] },
  { key: 'loans', label: 'Loan applications', icon: HandCoins, roles: ['FARMER'] },
  { key: 'queue', label: 'Review work queue', icon: ClipboardCheck, roles: ['MARKET_OFFICER'] },
  { key: 'disburse', label: 'Loan disbursement', icon: Coins, roles: ['SYSTEM_ADMIN'] },
  { key: 'people', label: 'People & access', icon: Users, roles: ['SYSTEM_ADMIN'] },
  { key: 'policies', label: 'Seasons & price guides', icon: SlidersHorizontal, roles: ['SYSTEM_ADMIN'] },
  { key: 'repayments', label: 'Record repayments', icon: Coins, roles: ['MARKET_OFFICER', 'SYSTEM_ADMIN'] },
  { key: 'reports', label: 'Reports & exports', icon: FileText },
  { key: 'assistant', label: 'AgriFin assistant', icon: MessageCircle },
]

function App() {
  const [theme, setTheme] = useState<'light' | 'dark'>(() =>
    window.localStorage.getItem('agrifin-theme') === 'dark' ? 'dark' : 'light',
  )
  const [principal, setPrincipal] = useState<Principal | null>(null)
  const [screen, setScreen] = useState<Screen>('dashboard')
  const [dashboard, setDashboard] = useState<
    FarmerDashboard | OfficerDashboard | AdminDashboard | null
  >(null)
  const [analytics, setAnalytics] = useState<Analytics | null>(null)
  const [districtLoanPortfolio, setDistrictLoanPortfolio] = useState<
    DistrictLoanPortfolio[] | null
  >(null)
  const [analyticsCommodities, setAnalyticsCommodities] = useState<AnalyticsCommodity[]>([])
  const [analyticsCommodityId, setAnalyticsCommodityId] = useState(51)
  const [forecasts, setForecasts] = useState<Forecast[]>([])
  const [markets, setMarkets] = useState<MarketPrice[]>([])
  const [harvestOptions, setHarvestOptions] = useState<HarvestOptions | null>(null)
  const [farmerLoans, setFarmerLoans] = useState<Loan[]>([])
  const [adminUsers, setAdminUsers] = useState<AdminUser[]>([])
  const [adminOptions, setAdminOptions] = useState<AdminOptions | null>(null)
  const [approvedLoans, setApprovedLoans] = useState<Loan[]>([])
  const [disbursedLoans, setDisbursedLoans] = useState<DisbursedLoan[]>([])
  const [loading, setLoading] = useState(true)
  const [working, setWorking] = useState(false)
  const [mobileNavOpen, setMobileNavOpen] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [assistantAnswer, setAssistantAnswer] = useState('')
  const [assistantQuestion, setAssistantQuestion] = useState('')

  useEffect(() => {
    document.documentElement.dataset.theme = theme
    window.localStorage.setItem('agrifin-theme', theme)
  }, [theme])

  const toggleTheme = () =>
    setTheme((currentTheme) => currentTheme === 'dark' ? 'light' : 'dark')

  const refresh = useCallback(async (user: Principal) => {
    setLoading(true)
    setError('')
    const failures: string[] = []
    const load = async <T,>(
      path: string,
      onSuccess: (value: T) => void,
    ): Promise<void> => {
      try {
        onSuccess(await request<T>(path))
      } catch (requestError) {
        failures.push(errorMessage(requestError))
      }
    }

    await Promise.all([
      load<DashboardResponse<
        FarmerDashboard | OfficerDashboard | AdminDashboard
      >>('/api/v1/dashboard/', (response) =>
        setDashboard(response.dashboard),
      ),
      load<{
        analytics: Analytics
        forecasts: Forecast[]
        commodities: AnalyticsCommodity[]
        selected_commodity_id: number
        district_loan_portfolio?: DistrictLoanPortfolio[]
      }>('/api/v1/analytics/?commodity_id=51', (response) => {
        setAnalytics(response.analytics)
        setDistrictLoanPortfolio(response.district_loan_portfolio ?? null)
        setForecasts(response.forecasts)
        setAnalyticsCommodities(response.commodities)
        setAnalyticsCommodityId(response.selected_commodity_id)
      }),
      load<{ markets: MarketPrice[] }>('/api/v1/markets/', (response) =>
        setMarkets(response.markets),
      ),
    ])

    if (user.roles.includes('FARMER')) {
      await Promise.all([
        load<HarvestOptions>('/api/v1/farmer/harvests/', setHarvestOptions),
        load<{ loans: Loan[] }>('/api/v1/farmer/loans/', (response) =>
          setFarmerLoans(response.loans),
        ),
      ])
    }

    if (user.roles.includes('MARKET_OFFICER')) {
      await load<{ queue: OfficerDashboard }>(
        '/api/v1/officer/queue/',
        (response) => setDashboard(response.queue),
      )
    }

    if (
      user.roles.includes('MARKET_OFFICER') ||
      user.roles.includes('SYSTEM_ADMIN')
    ) {
      await load<{ disbursed_loans: DisbursedLoan[] }>(
        '/api/v1/repayment-options/',
        (response) => setDisbursedLoans(response.disbursed_loans),
      )
    }

    if (user.roles.includes('SYSTEM_ADMIN')) {
      await Promise.all([
        load<{ users: AdminUser[]; options: AdminOptions }>(
          '/api/v1/admin/users/',
          (response) => {
            setAdminUsers(response.users)
            setAdminOptions(response.options)
          },
        ),
        load<{ approved_loans: Loan[] }>(
          '/api/v1/admin/approved-loans/',
          (response) => setApprovedLoans(response.approved_loans),
        ),
      ])
    }

    if (failures.length) {
      setError(`Some workspace data could not be loaded: ${[...new Set(failures)].join(' ')}`)
    }
    setLoading(false)
  }, [])

  async function selectAnalyticsCommodity(commodityId: number) {
    setAnalyticsCommodityId(commodityId)
    setLoading(true)
    setError('')
    try {
      const response = await request<{
        analytics: Analytics
        forecasts: Forecast[]
        commodities: AnalyticsCommodity[]
      }>(`/api/v1/analytics/?commodity_id=${commodityId}`)
      setAnalytics(response.analytics)
      setForecasts(response.forecasts)
      setAnalyticsCommodities(response.commodities)
    } catch (requestError) {
      setError(errorMessage(requestError))
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    let active = true
    initializeSession()
      .then((session) => {
        if (!active) return
        if (session.authenticated && session.principal) {
          setPrincipal(session.principal)
          void refresh(session.principal)
        } else {
          setLoading(false)
        }
      })
      .catch((requestError: unknown) => {
        if (active) {
          setError(errorMessage(requestError))
          setLoading(false)
        }
      })
    return () => {
      active = false
    }
  }, [refresh])

  const allowedNavigation = useMemo(
    () =>
      navigation.filter(
        (item) =>
          !item.roles ||
          item.roles.some((role) => principal?.roles.includes(role)),
      ),
    [principal],
  )

  async function handleSignIn(username: string, password: string) {
    setWorking(true)
    setError('')
    try {
      const response = await signIn(username, password)
      setPrincipal(response.principal)
      setNotice(`Welcome back, ${response.principal.username}.`)
      await refresh(response.principal)
    } catch (requestError) {
      setError(errorMessage(requestError))
    } finally {
      setWorking(false)
    }
  }

  async function handleSignOut() {
    setWorking(true)
    try {
      await signOut()
      setPrincipal(null)
      setDashboard(null)
      setScreen('dashboard')
      setNotice('')
    } catch (requestError) {
      setError(errorMessage(requestError))
    } finally {
      setWorking(false)
    }
  }

  async function perform(
    url: string,
    method: 'POST' | 'PATCH',
    body: unknown,
    successText: string,
  ) {
    setWorking(true)
    setError('')
    try {
      await request(url, { method, body: JSON.stringify(body) })
      setNotice(successText)
      if (principal) await refresh(principal)
    } catch (requestError) {
      setError(errorMessage(requestError))
    } finally {
      setWorking(false)
    }
  }

  async function askAssistant(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setWorking(true)
    setError('')
    setAssistantAnswer('')
    try {
      const response = await request<{ answer: string }>('/api/v1/assistant/', {
        method: 'POST',
        body: JSON.stringify({ question: assistantQuestion }),
      })
      setAssistantAnswer(response.answer)
    } catch (requestError) {
      setError(errorMessage(requestError))
    } finally {
      setWorking(false)
    }
  }

  if (!principal) {
    return (
      <SignIn
        error={error}
        working={working || loading}
        onSubmit={handleSignIn}
        theme={theme}
        onToggleTheme={toggleTheme}
      />
    )
  }

  return (
    <div className="app-shell">
      {mobileNavOpen && (
        <button
          className="mobile-backdrop"
          aria-label="Close navigation"
          onClick={() => setMobileNavOpen(false)}
        />
      )}
      <aside className={`sidebar ${mobileNavOpen ? 'sidebar-open' : ''}`}>
        <div className="brand-lockup">
          <div className="brand-icon"><Sprout size={21} /></div>
          <div>
            <strong>AgriFin</strong>
            <span>FINANCE FOR FARMERS</span>
          </div>
          <button
            className="icon-button mobile-close"
            aria-label="Close menu"
            onClick={() => setMobileNavOpen(false)}
          >
            <X size={18} />
          </button>
        </div>
        <div className="workspace-label">WORKSPACE</div>
        <nav className="main-nav" aria-label="Main navigation">
          {allowedNavigation.map(({ key, label, icon: Icon }) => (
            <button
              key={key}
              className={`nav-link ${screen === key ? 'nav-link-active' : ''}`}
              onClick={() => {
                setScreen(key)
                setMobileNavOpen(false)
                setError('')
                setNotice('')
              }}
            >
              <Icon size={18} strokeWidth={1.8} />
              <span>{label}</span>
              {key === 'queue' &&
                'pending_loans' in (dashboard ?? {}) &&
                (dashboard as OfficerDashboard).pending_loans.length > 0 && (
                  <span className="nav-count">
                    {(dashboard as OfficerDashboard).pending_loans.length}
                  </span>
                )}
            </button>
          ))}
        </nav>
        <div className="sidebar-bottom">
          <div className="database-status">
            <span className="status-dot" />
            <div><strong>Oracle connected</strong><small>Live project data</small></div>
          </div>
          <div className="profile-card">
            <div className="avatar">{initials(principal.username)}</div>
            <div className="profile-copy">
              <strong>{principal.farmer_name || principal.username}</strong>
              <small>{primaryRole(principal.roles)}</small>
            </div>
            <button
              className="icon-button profile-menu"
              onClick={handleSignOut}
              aria-label="Sign out"
              title="Sign out"
              disabled={working}
            >
              <LogOut size={17} />
            </button>
          </div>
        </div>
      </aside>

      <main className="main-area">
        <header className="topbar">
          <button
            className="icon-button mobile-menu"
            aria-label="Open menu"
            onClick={() => setMobileNavOpen(true)}
          >
            <Menu size={20} />
          </button>
          <div className="breadcrumb">
            <span>AgriFin</span><span className="breadcrumb-slash">/</span>
            <strong>{allowedNavigation.find((item) => item.key === screen)?.label ?? 'Overview'}</strong>
          </div>
          <div className="topbar-actions">
            <ThemeToggle theme={theme} onToggle={toggleTheme} />
            <span className="live-indicator"><i /> Live system</span>
            <button className="icon-button" aria-label="Help" title="AgriFin help">
              <CircleHelp size={18} />
            </button>
            <button
              className="icon-button"
              aria-label="Refresh data"
              title="Refresh live data"
              onClick={() => void refresh(principal)}
              disabled={loading}
            >
              <Activity size={18} className={loading ? 'spin' : ''} />
            </button>
          </div>
        </header>

        <div className="content-area">
          {error && (
            <div className="alert alert-error" role="alert">
              <X size={17} /><span>{error}</span>
              <button className="alert-close" onClick={() => setError('')} aria-label="Dismiss error"><X size={16} /></button>
            </div>
          )}
          {notice && (
            <div className="alert alert-success" role="status">
              <Check size={17} /><span>{notice}</span>
              <button className="alert-close" onClick={() => setNotice('')} aria-label="Dismiss message"><X size={16} /></button>
            </div>
          )}
          {loading && <div className="loading-line"><span /> Loading current Oracle data…</div>}
          {screen === 'dashboard' && (
            <DashboardPage
              principal={principal}
              dashboard={dashboard}
              markets={markets}
              analytics={analytics}
              setScreen={setScreen}
              loading={loading}
            />
          )}
          {screen === 'markets' && <MarketsPage markets={markets} forecasts={forecasts} />}
          {screen === 'analytics' && (
            <AnalyticsPage
              analytics={analytics}
              districtLoanPortfolio={districtLoanPortfolio}
              forecasts={forecasts}
              commodities={analyticsCommodities}
              selectedCommodityId={analyticsCommodityId}
              working={loading}
              onCommodityChange={selectAnalyticsCommodity}
            />
          )}
          {screen === 'harvests' && (
            <HarvestsPage
              data={harvestOptions}
              working={working}
              onCreate={(body) =>
                perform('/api/v1/farmer/harvests/', 'POST', body, 'Harvest submitted for officer verification.')
              }
              onRecordSale={(body) =>
                perform('/api/v1/farmer/sales/', 'POST', body, 'Sale recorded and remaining inventory updated.')
              }
            />
          )}
          {screen === 'loans' && (
            <LoansPage
              loans={farmerLoans}
              dashboard={dashboard as FarmerDashboard}
              commodities={harvestOptions?.commodities ?? []}
              working={working}
              onApply={(body) =>
                perform('/api/v1/farmer/loans/', 'POST', body, 'Loan application submitted.')
              }
            />
          )}
          {screen === 'queue' && (
            <QueuePage
              queue={dashboard as OfficerDashboard}
              working={working}
              onReviewLoan={(loanId, decision) =>
                perform(
                  `/api/v1/officer/loans/${loanId}/review/`,
                  'POST',
                  { decision, notes: '' },
                  `Loan ${loanId} ${decision.toLowerCase()}.`,
                )
              }
              onVerifyHarvest={(harvestId, decision) =>
                perform(
                  `/api/v1/officer/harvests/${harvestId}/verify/`,
                  'POST',
                  { decision, notes: '' },
                  `Harvest ${harvestId} marked ${decision.toLowerCase()}.`,
                )
              }
            />
          )}
          {screen === 'disburse' && (
            <DisbursePage
              loans={approvedLoans}
              working={working}
              onDisburse={(loanId) =>
                perform(
                  `/api/v1/admin/loans/${loanId}/disburse/`,
                  'POST',
                  {},
                  `Loan ${loanId} marked as disbursed.`,
                )
              }
            />
          )}
          {screen === 'people' && (
            <PeoplePage
              users={adminUsers}
              options={adminOptions}
              working={working}
              onCreateUser={(body) =>
                perform('/api/v1/admin/users/', 'POST', body, 'Application login created.')
              }
              onCreateFarmer={(body) =>
                perform('/api/v1/admin/farmers/', 'POST', body, 'Farmer profile and login created.')
              }
              onUpdate={(appUserId, body) =>
                perform(
                  `/api/v1/admin/users/${appUserId}/`,
                  'PATCH',
                  body,
                  'Account access updated.',
                )
              }
            />
          )}
          {screen === 'policies' && (
            <AdminPoliciesPage
              options={adminOptions}
              working={working}
              onCreateSeason={(body) =>
                perform('/api/v1/admin/seasons/', 'POST', body, 'Harvest season created.')
              }
              onRenameSeason={(oldCode, newCode) =>
                perform(
                  `/api/v1/admin/seasons/${encodeURIComponent(oldCode)}/`,
                  'PATCH',
                  { season_code: newCode },
                  'Season code updated; linked harvest records were preserved.',
                )
              }
              onSetPricePolicy={(body) =>
                perform('/api/v1/admin/price-policies/', 'POST', body, 'Commodity price guide saved.')
              }
              onSetCreditRiskPolicy={(body) =>
                perform('/api/v1/admin/credit-risk-policy/', 'PATCH', body, 'Credit-risk rules saved.')
              }
            />
          )}
          {screen === 'repayments' && (
            <RepaymentsPage
              loans={disbursedLoans}
              working={working}
              onRecord={(body) =>
                perform('/api/v1/repayments/', 'POST', body, 'Payment receipt recorded and audited.')
              }
            />
          )}
          {screen === 'reports' && <ReportsPage />}
          {screen === 'assistant' && (
            <AssistantPage
              question={assistantQuestion}
              answer={assistantAnswer}
              working={working}
              onQuestionChange={setAssistantQuestion}
              onSubmit={askAssistant}
            />
          )}
          <footer className="page-footer">
            <span>AgriFin · Rwanda farmer finance & market intelligence</span>
            <span>Database rules enforced by Oracle PL/SQL</span>
          </footer>
        </div>
      </main>
    </div>
  )
}

function ThemeToggle({
  theme,
  onToggle,
}: {
  theme: 'light' | 'dark'
  onToggle: () => void
}) {
  const nextTheme = theme === 'dark' ? 'light' : 'dark'

  return (
    <button
      className="icon-button theme-toggle"
      type="button"
      aria-label={`Switch to ${nextTheme} mode`}
      aria-pressed={theme === 'dark'}
      title={`Switch to ${nextTheme} mode`}
      onClick={onToggle}
    >
      {theme === 'dark' ? <Sun size={18} /> : <Moon size={18} />}
    </button>
  )
}

function SignIn({
  error,
  working,
  onSubmit,
  theme,
  onToggleTheme,
}: {
  error: string
  working: boolean
  onSubmit: (username: string, password: string) => Promise<void>
  theme: 'light' | 'dark'
  onToggleTheme: () => void
}) {
  const [username, setUsername] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    await onSubmit(username, password)
  }

  return (
    <div className="login-shell">
      <div className="login-decoration">
        <div className="login-brand"><span className="brand-icon"><Sprout size={22} /></span><strong>AgriFin</strong></div>
        <div className="login-story">
          <span className="eyebrow light-eyebrow">FINANCE THAT GROWS WITH YOU</span>
          <h1>Better harvests.<br />Stronger futures.</h1>
          <p>Market insight and responsible credit, built around Rwanda’s farming communities.</p>
        </div>
        <div className="login-art" aria-hidden="true">
          <div className="sun" />
          <div className="field field-back" />
          <div className="field field-mid" />
          <div className="field field-front" />
          <Sprout className="field-sprout sprout-one" size={65} />
          <Sprout className="field-sprout sprout-two" size={88} />
          <Wheat className="field-wheat" size={56} />
        </div>
        <small className="login-caption">SUPPORTING RWANDA’S AGRICULTURAL ECONOMY</small>
      </div>
      <div className="login-panel">
        <ThemeToggle theme={theme} onToggle={onToggleTheme} />
        <div className="login-form-wrap">
          <div className="login-mobile-brand"><span className="brand-icon"><Sprout size={20} /></span><strong>AgriFin</strong></div>
          <span className="eyebrow">WELCOME BACK</span>
          <h2>Sign in to your account</h2>
          <p className="muted">Use the AgriFin login created for your account.</p>
          {error && <div className="alert alert-error" role="alert"><X size={17} />{error}</div>}
          <form onSubmit={submit} className="stack-form login-form">
            <label>
              Username
              <input
                autoComplete="username"
                required
                value={username}
                onChange={(event) => setUsername(event.target.value)}
                placeholder="Enter your username"
              />
            </label>
            <label>
              Password
              <span className="password-field">
                <input
                  type={showPassword ? 'text' : 'password'}
                  autoComplete="current-password"
                  required
                  value={password}
                  onChange={(event) => setPassword(event.target.value)}
                  placeholder="Enter your password"
                />
                <button type="button" className="password-toggle" onClick={() => setShowPassword((shown) => !shown)}>
                  {showPassword ? 'Hide' : 'Show'}
                </button>
              </span>
            </label>
            <button className="button button-primary button-wide" type="submit" disabled={working}>
              {working ? <><span className="button-spinner" /> Signing in…</> : <>Sign in <ArrowRight size={17} /></>}
            </button>
          </form>
          <div className="login-security"><ShieldCheck size={17} /><span>Protected by your AgriFin database account and session.</span></div>
          <p className="login-note">Need an account? Ask your AgriFin administrator to create one.</p>
        </div>
        <small className="login-footer">AGRIFIN · BUILT FOR RWANDA</small>
      </div>
    </div>
  )
}

function DashboardPage({
  principal,
  dashboard,
  markets,
  analytics,
  setScreen,
  loading,
}: {
  principal: Principal
  dashboard: FarmerDashboard | OfficerDashboard | AdminDashboard | null
  markets: MarketPrice[]
  analytics: Analytics | null
  setScreen: (screen: Screen) => void
  loading: boolean
}) {
  const role = primaryRole(principal.roles)
  const farmer = principal.roles.includes('FARMER')
  const officer = principal.roles.includes('MARKET_OFFICER')
  const admin = principal.roles.includes('SYSTEM_ADMIN')
  const farmerData = farmer ? dashboard as FarmerDashboard | null : null
  const officerData = officer ? dashboard as OfficerDashboard | null : null
  const adminData = admin ? dashboard as AdminDashboard | null : null
  const greetingName = principal.farmer_name || principal.username

  return (
    <>
      <div className="welcome-row">
        <div>
          <span className="eyebrow">{role.toUpperCase()} WORKSPACE</span>
          <h1>Good day, {greetingName.split(' ')[0]} <span className="wave">✦</span></h1>
          <p className="muted">
            {farmer
              ? 'Here is your latest farm and finance activity.'
              : officer
                ? 'Review applications and harvest records that need your attention.'
                : 'Monitor platform activity, accounts, and application health.'}
          </p>
        </div>
        <button className="button button-primary" onClick={() => setScreen(farmer ? 'harvests' : officer ? 'queue' : 'people')}>
          {farmer ? <><Sprout size={17} /> Record harvest</> : officer ? <><ClipboardCheck size={17} /> Open work queue</> : <><Users size={17} /> Manage accounts</>}
        </button>
      </div>

      {farmerData && (
        <>
          <div className="metrics-grid">
            <MetricCard icon={HandCoins} label="Loan ceiling" value={farmerData.max_loan == null ? '—' : money(farmerData.max_loan)} detail={farmerData.max_loan == null ? 'Two benchmarked seasons required' : '50% of benchmarked harvest value'} tone="green" />
            <MetricCard icon={Activity} label="Open loan requests" value={number(farmerData.active_loan_count)} detail={`${money(farmerData.active_loan_amount)} requested`} tone="blue" />
            <MetricCard icon={Wheat} label="Harvest records" value={(farmerData.crop_performance ?? []).reduce((total, crop) => total + Number(crop.harvest_count || 0), 0)} detail={`${farmerData.season_performance?.length ?? 0} recorded seasons`} tone="gold" />
            <MetricCard icon={ShoppingBag} label="Sales proceeds" value={money(farmerData.sales_summary?.gross_sales_rwf)} detail={`${number(farmerData.sales_summary?.sold_quantity_kg)} kg sold · ${number(farmerData.sales_summary?.remaining_quantity_kg)} kg remaining`} tone="green" />
            <MetricCard icon={Coins} label="Payments recorded" value={money(farmerData.total_repaid)} detail="Cumulative receipts, not an outstanding balance" tone="purple" />
          </div>
          <section className="field-to-market">
            <div className="field-to-market-heading">
              <div>
                <span className="field-to-market-eyebrow"><TrendingUp size={13} /> FIELD-TO-MARKET TRACKER</span>
                <h2>See how each harvest turns into sales</h2>
                <p>Follow recorded production, sales and unsold stock across your seasons.</p>
              </div>
              <div className="field-to-market-badge"><Activity size={15} /> Oracle-recorded activity</div>
            </div>
            <div className="field-to-market-grid">
              <div className="season-performance">
                <div className="insight-subheading">
                  <div><strong>Season by season</strong><small>Harvested quantity compared with sold quantity</small></div>
                  <div className="production-legend"><span><i className="legend-harvested" /> Harvested</span><span><i className="legend-sold" /> Sold</span></div>
                </div>
                <SeasonPerformanceChart rows={farmerData.season_performance ?? []} />
              </div>
              <div className="crop-performance">
                <div className="insight-subheading">
                  <div><strong>Crop scorecard</strong><small>Actual gross proceeds from recorded sales</small></div>
                </div>
                {(farmerData.crop_performance ?? []).length ? (farmerData.crop_performance ?? []).map((crop) => {
                  const harvested = Number(crop.harvested_quantity_kg) || 0
                  const sold = Number(crop.sold_quantity_kg) || 0
                  const soldPercent = harvested > 0 ? Math.min((sold / harvested) * 100, 100) : 0
                  return (
                    <div className="crop-scorecard" key={crop.commodity_name}>
                      <div className="crop-scorecard-heading"><strong>{crop.commodity_name}</strong><span>{number(crop.harvest_count)} harvests</span></div>
                      <div className="crop-quantity-line"><span>{number(crop.sold_quantity_kg)} of {number(crop.harvested_quantity_kg)} kg sold</span><strong>{soldPercent.toFixed(0)}%</strong></div>
                      <div className="crop-progress"><span style={{ width: `${soldPercent}%` }} /></div>
                      <div className="crop-scorecard-footer">
                        <span><small>Gross proceeds</small><strong>{money(crop.gross_sales_rwf)}</strong></span>
                        <span><small>Still in stock</small><strong>{number(crop.remaining_quantity_kg)} kg</strong></span>
                      </div>
                      {crop.realized_price_per_kg != null && <div className="crop-realized-price">Average realized price <strong>{money(crop.realized_price_per_kg)} / kg</strong></div>}
                    </div>
                  )
                }) : <div className="insight-empty"><Sprout size={19} /><span>Record your first harvest to build your crop scorecard.</span></div>}
              </div>
            </div>
            <div className="field-to-market-note"><CircleHelp size={13} /> Gross proceeds reflect sales recorded in AgriFin; they are not net profit because farm expenses are not tracked here.</div>
          </section>
          <div className="dashboard-grid">
            <section className="panel panel-span-two">
              <PanelHeading title="Recent harvest activity" subtitle="Your latest submissions and market benchmarks" action="View harvests" onAction={() => setScreen('harvests')} />
              <HarvestTable rows={farmerData.recent_harvests ?? []} empty="No harvest submissions yet." />
            </section>
            <section className="panel">
              <PanelHeading title="Loan journey" subtitle="Latest applications and decisions" action="View loans" onAction={() => setScreen('loans')} />
              <LoanList rows={farmerData.recent_loans ?? []} empty="No loan applications yet." />
            </section>
            <section className="panel">
              <PanelHeading title="Market pulse" subtitle="Recent comparable prices in your area" action="Explore markets" onAction={() => setScreen('markets')} />
              <MarketList rows={markets.slice(0, 5)} />
            </section>
          </div>
        </>
      )}

      {officerData && (
        <>
          <div className="metrics-grid">
            <MetricCard icon={HandCoins} label="Pending applications" value={number(officerData.loan_summary?.pending_loan_count)} detail={`${money(officerData.loan_summary?.pending_loan_amount)} requested`} tone="blue" />
            <MetricCard icon={Wheat} label="Harvests to verify" value={officerData.pending_harvests?.length ?? 0} detail="Pending officer review" tone="gold" />
            <MetricCard icon={BadgeCheck} label="Approved, awaiting admin" value={officerData.approved_loans?.length ?? 0} detail="Ready for disbursement" tone="green" />
            <MetricCard icon={Search} label="Flagged price records" value={officerData.flagged_harvests?.length ?? 0} detail="Review price deviations" tone="purple" />
          </div>
          <div className="dashboard-grid">
            <section className="panel panel-span-two">
              <PanelHeading title="Applications awaiting review" subtitle="Decisions are validated and audited in Oracle" action="Open queue" onAction={() => setScreen('queue')} />
              <LoanTable rows={officerData.pending_loans ?? []} empty="No loan applications are waiting for review." />
            </section>
            <section className="panel">
              <PanelHeading title="Harvest verification" subtitle="Farmer-submitted records" action="Open queue" onAction={() => setScreen('queue')} />
              <HarvestTable rows={officerData.pending_harvests ?? []} empty="No harvests are waiting for review." />
            </section>
            <section className="panel">
              <PanelHeading title="Rwanda maize prices" subtitle="Latest monthly median prices" action="View analytics" onAction={() => setScreen('analytics')} />
              <TrendChart points={analytics?.monthly_prices ?? []} />
            </section>
          </div>
        </>
      )}

      {adminData && (
        <>
          <div className="metrics-grid">
            <MetricCard icon={Users} label="Application users" value={number(adminData.totals?.app_user_count)} detail={`${number(adminData.totals?.active_login_count)} active accounts`} tone="green" />
            <MetricCard icon={HandCoins} label="Loan records" value={number(adminData.totals?.loan_count)} detail="Tracked through governed states" tone="blue" />
            <MetricCard icon={Database} label="WFP price observations" value={number(adminData.totals?.food_price_count)} detail="Loaded market history" tone="gold" />
            <MetricCard icon={ShieldCheck} label="Audit events" value={number(adminData.totals?.audit_count)} detail="Database-triggered records" tone="purple" />
          </div>
          <div className="dashboard-grid">
            <section className="panel panel-span-two">
              <PanelHeading title="Platform health" subtitle="Oracle packages and triggers that govern AgriFin" action="View access" onAction={() => setScreen('people')} />
              <ObjectHealth objects={adminData.objects ?? []} errors={adminData.errors ?? []} missing={adminData.missing_or_invalid_objects ?? []} />
            </section>
            <section className="panel">
              <PanelHeading title="Users by role" subtitle="Active application access" action="Manage users" onAction={() => setScreen('people')} />
              <div className="role-counts">
                {(adminData.role_counts ?? []).map((item) => (
                  <div className="role-count" key={item.role_name}><span>{humanRole(item.role_name)}</span><strong>{number(item.active_user_count)}</strong></div>
                ))}
              </div>
            </section>
            <section className="panel">
              <PanelHeading title="Latest audit activity" subtitle="Captured by Oracle audit triggers" action="View reports" onAction={() => setScreen('reports')} />
              <AuditList rows={adminData.recent_audit ?? []} />
            </section>
          </div>
        </>
      )}

      {!dashboard && !loading && (
        <section className="empty-panel">
          <Database size={28} />
          <h2>Dashboard data is not available</h2>
          <p>Confirm the Oracle workflow migration and AgriFin packages are installed, then refresh.</p>
        </section>
      )}
    </>
  )
}

function MarketsPage({ markets, forecasts }: { markets: MarketPrice[]; forecasts: Forecast[] }) {
  return (
    <>
      <PageTitle eyebrow="MARKET INTELLIGENCE" title="Markets & forecasts" subtitle="Latest comparable WFP market prices and saved maize model predictions." />
      <div className="metrics-grid metrics-three">
        <MetricCard icon={TrendingUp} label="Comparable market quotes" value={markets.length} detail="Retail, per-kg prices" tone="green" />
        <MetricCard icon={BarChart3} label="Saved forecasts" value={forecasts.length} detail="Latest model run from Oracle" tone="blue" />
        <MetricCard icon={Database} label="Data source" value="WFP Rwanda" detail="Loaded observations and local forecast view" tone="gold" />
      </div>
      <div className="dashboard-grid">
        <section className="panel panel-span-two">
          <PanelHeading title="Latest district market prices" subtitle="Newest quote by market and commodity" />
          <div className="table-scroll"><table><thead><tr><th>Commodity</th><th>Market</th><th>Price / unit</th><th>Observed</th></tr></thead>
            <tbody>{markets.map((row, index) => <tr key={`${row.commodity_name}-${row.market_name}-${index}`}><td><strong>{row.commodity_name}</strong></td><td>{row.market_name}</td><td className="money-cell">{money(row.price_rwf)} <small>/{row.unit}</small></td><td>{day(row.price_date)}</td></tr>)}</tbody>
          </table>{markets.length === 0 && <EmptyRows text="No comparable market prices are available." />}</div>
        </section>
        <section className="panel">
          <PanelHeading title="Forecast confidence" subtitle="Holdout error reported for the saved model" />
          {forecasts.length ? (
            <div className="forecast-summary">
              <div className="forecast-icon"><TrendingUp size={21} /></div>
              <div><span className="muted">Next predicted price</span><strong>{money(forecasts[0].predicted_price_rwf)} <small>/{forecasts[0].unit}</small></strong><span className="muted">{forecasts[0].commodity_name} · {day(forecasts[0].forecast_month)}</span></div>
              <div className="forecast-error">Holdout MAE <strong>{money(forecasts[0].holdout_mae_rwf)}</strong></div>
            </div>
          ) : <EmptyRows text="No saved forecasts were found in Oracle." />}
        </section>
      </div>
      <section className="panel">
        <PanelHeading title="Forecast series" subtitle="Saved price predictions by month and model" />
        <div className="table-scroll"><table><thead><tr><th>Forecast month</th><th>Commodity</th><th>Model</th><th>Prediction</th><th>Holdout MAE</th></tr></thead>
          <tbody>{forecasts.map((item, index) => <tr key={`${item.model_name}-${item.forecast_month}-${index}`}><td>{day(item.forecast_month)}</td><td>{item.commodity_name}</td><td><span className="pill pill-neutral">{item.model_name}</span></td><td className="money-cell">{money(item.predicted_price_rwf)} <small>/{item.unit}</small></td><td>{money(item.holdout_mae_rwf)}</td></tr>)}</tbody>
        </table>{forecasts.length === 0 && <EmptyRows text="No forecast rows to display." />}</div>
      </section>
    </>
  )
}

function AnalyticsPage({
  analytics,
  districtLoanPortfolio,
  forecasts,
  commodities,
  selectedCommodityId,
  working,
  onCommodityChange,
}: {
  analytics: Analytics | null
  districtLoanPortfolio: DistrictLoanPortfolio[] | null
  forecasts: Forecast[]
  commodities: AnalyticsCommodity[]
  selectedCommodityId: number
  working: boolean
  onCommodityChange: (commodityId: number) => void
}) {
  const selectedCommodity = commodities.find(
    (commodity) => commodity.commodity_id === selectedCommodityId,
  )
  return (
    <>
      <PageTitle eyebrow="DATA & INSIGHTS" title="Insights & analytics" subtitle="Compare historical prices for Rwanda's comparable per-kilogram commodities and inspect provincial differences." />
      <section className="panel analytics-filter">
        <label>
          Commodity price history
          <select
            value={selectedCommodityId}
            onChange={(event) => onCommodityChange(Number(event.target.value))}
            disabled={working || !commodities.length}
          >
            {commodities.map((commodity) => (
              <option value={commodity.commodity_id} key={commodity.commodity_id}>
                {commodity.commodity_name} · {number(commodity.observation_count)} observations
              </option>
            ))}
          </select>
        </label>
        <span className="muted">{commodities.length} comparable commodities available</span>
      </section>
      <div className="dashboard-grid">
        <section className="panel panel-span-two">
          <PanelHeading title={`${selectedCommodity?.commodity_name ?? 'Commodity'} median price trend`} subtitle="Monthly WFP retail observations · RWF per kg" />
          <TrendChart points={analytics?.monthly_prices ?? []} large commodityName={selectedCommodity?.commodity_name} />
          <div className="chart-footnote"><span><i className="legend-dot" />Median price</span><span>Historical observations are not a guarantee of future prices.</span></div>
        </section>
        <section className="panel">
          <PanelHeading title="Provincial price comparison" subtitle={`${selectedCommodity?.commodity_name ?? 'Selected commodity'} · latest month`} />
          <ProvinceBars points={analytics?.province_prices ?? []} />
        </section>
        <section className="panel panel-span-two">
          <PanelHeading title="Irish potato prices: Musanze vs Huye" subtitle="Monthly WFP retail medians · RWF per kg" />
          <DistrictPriceComparison points={analytics?.district_potato_comparison ?? []} />
        </section>
        <section className="panel">
          <PanelHeading title="Maize price forecast" subtitle="Latest persisted maize-model predictions; historical crop trends are shown separately" />
          {forecasts.slice(0, 5).map((item, index) => (
            <div className="forecast-row" key={`${item.forecast_month}-${index}`}>
              <div className="forecast-month">{day(item.forecast_month)}</div>
              <div className="forecast-row-copy"><strong>{money(item.predicted_price_rwf)}</strong><small>{item.model_name} · MAE {money(item.holdout_mae_rwf)}</small></div>
              <TrendingUp size={17} className="trend-icon" />
            </div>
          ))}
          {!forecasts.length && <EmptyRows text="No forecast data is currently available." />}
        </section>
        <section className="panel panel-span-two">
          <PanelHeading title="Data quality overview" subtitle="Latest outlier summary produced by the AgriFin data pipeline" />
          <div className="data-quality-grid">
            {(analytics?.outlier_summary ?? []).slice(0, 6).map((item, index) => (
              <div className="quality-card" key={index}><span>{item.flag_reason || 'Flagged observations'}</span><strong>{number(item.flagged_rows)}</strong></div>
            ))}
            {!analytics?.outlier_summary?.length && <EmptyRows text="No outlier summary rows are available." />}
          </div>
        </section>
        <section className="panel">
          <PanelHeading title="Harvest price checks" subtitle="Listings outside the WFP benchmark tolerance · last 30 days" />
          <div className="quality-card deviation-summary">
            <span>WFP-band rejections</span>
            <strong>{number(analytics?.recent_price_deviations?.deviation_count)}</strong>
          </div>
          <p className="chart-footnote">
            {analytics?.recent_price_deviations?.latest_attempted_at
              ? `Most recent attempt: ${day(analytics.recent_price_deviations.latest_attempted_at)}`
              : 'No WFP-band rejections recorded in this period.'}
          </p>
        </section>
        {districtLoanPortfolio !== null && (
          <section className="panel panel-span-two">
            <PanelHeading
              title="District loan portfolio"
              subtitle="Approved principal and outstanding balances by farmer district; default rate uses disbursed loans only."
            />
            <div className="table-scroll">
              <table>
                <thead>
                  <tr>
                    <th>District</th>
                    <th>Loans</th>
                    <th>Approved principal</th>
                    <th>Outstanding balance</th>
                    <th>Defaulted loans</th>
                    <th>Default rate</th>
                  </tr>
                </thead>
                <tbody>
                  {districtLoanPortfolio.map((row) => (
                    <tr key={row.district_id}>
                      <td><strong>{row.district_name}</strong></td>
                      <td>{number(row.loan_count)}</td>
                      <td className="money-cell">{money(row.approved_principal_rwf)}</td>
                      <td className="money-cell">{money(row.outstanding_balance_rwf)}</td>
                      <td>{number(row.defaulted_loan_count)}</td>
                      <td>
                        {row.disbursed_loan_default_rate_pct == null
                          ? '—'
                          : `${number(row.disbursed_loan_default_rate_pct)}%`}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {!districtLoanPortfolio.length && (
                <EmptyRows text="No district loan portfolio data is available." />
              )}
            </div>
          </section>
        )}
      </div>
    </>
  )
}

function HarvestsPage({
  data,
  working,
  onCreate,
  onRecordSale,
}: {
  data: HarvestOptions | null
  working: boolean
  onCreate: (body: Record<string, unknown>) => Promise<void>
  onRecordSale: (body: Record<string, unknown>) => Promise<void>
}) {
  const [commodityId, setCommodityId] = useState('')
  const [quantity, setQuantity] = useState('')
  const [listingPrice, setListingPrice] = useState('')
  const [saleHarvestId, setSaleHarvestId] = useState('')
  const [saleQuantity, setSaleQuantity] = useState('')
  const [salePrice, setSalePrice] = useState('')
  const commodity = data?.commodities.find(
    (item) => String(item.commodity_id) === commodityId,
  )
  const expectedValue = Number(quantity || 0) * Number(listingPrice || 0)
  const saleHarvest = data?.harvests.find(
    (item) => String(item.harvest_id) === saleHarvestId,
  )
  const remainingForSale = Number(saleHarvest?.remaining_quantity_kg ?? 0)

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    void onCreate({
      commodity_id: commodityId,
      season_code: form.get('season_code'),
      harvest_date: form.get('harvest_date'),
      quantity_kg: quantity,
      listing_price: listingPrice,
    })
  }

  function submitSale(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    void onRecordSale({
      harvest_id: saleHarvestId,
      quantity_kg: saleQuantity,
      price_per_kg: salePrice,
    })
  }

  return (
    <>
      <PageTitle eyebrow="FARM RECORDS" title="Harvests & sales" subtitle="Track each harvest lot, view trusted local and admin-agreed price guidance, and record partial sales at the actual price received." />
      <div className="dashboard-grid">
        <section className="panel">
          <PanelHeading title="Record a harvest" subtitle="New submissions enter the officer verification queue" />
          <form className="stack-form" onSubmit={submit}>
            <label>Commodity<select name="commodity_id" required value={commodityId} onChange={(event) => {
              const nextId = event.target.value
              const nextCommodity = data?.commodities.find((item) => String(item.commodity_id) === nextId)
              setCommodityId(nextId)
              setListingPrice(String(nextCommodity?.agreed_price_rwf ?? nextCommodity?.wfp_benchmark_price ?? ''))
            }}><option value="" disabled>Select a comparable commodity</option>{data?.commodities.map((item) => <option value={item.commodity_id} key={item.commodity_id}>{item.commodity_name}</option>)}</select></label>
            <label>Current season<select name="season_code" required defaultValue=""><option value="" disabled>Select season</option>{data?.seasons.map((item) => <option value={item.season_code} key={item.season_code}>{item.season_code} · {day(item.season_start_date)}–{day(item.season_end_date)}</option>)}</select></label>
            <label>Harvest date<input name="harvest_date" type="date" required /></label>
            <div className="form-two-col">
              <label>Quantity (kg)<input name="quantity_kg" type="number" min="0.01" step="0.01" required value={quantity} onChange={(event) => setQuantity(event.target.value)} placeholder="e.g. 250" /></label>
              <label>Listing price (RWF/kg)<input name="listing_price" type="number" min="0.01" step="0.01" required value={listingPrice} onChange={(event) => setListingPrice(event.target.value)} placeholder="e.g. 480" /></label>
            </div>
            {commodity && <div className="notice-card"><TrendingUp size={18} /><div><strong>{commodity.agreed_price_rwf != null ? `Admin agreed reference: ${money(commodity.agreed_price_rwf)}/kg` : `Latest local WFP quote: ${money(commodity.wfp_benchmark_price)}/kg`}</strong><span>{commodity.minimum_price_rwf != null && commodity.maximum_price_rwf != null ? `Admin guidance range ${money(commodity.minimum_price_rwf)}–${money(commodity.maximum_price_rwf)} per kg.` : 'No admin price band is set; Oracle applies the existing 20% WFP tolerance.'} {commodity.wfp_price_date ? `WFP quote observed ${day(commodity.wfp_price_date)}.` : 'No local WFP quote is available; an admin price guide is required.'}</span></div></div>}
            <div className="form-hint"><Coins size={16} />Estimated value at your listing price: <strong>{money(expectedValue)} RWF</strong>. Actual sale proceeds are recorded separately and may differ.</div>
            <button className="button button-primary" type="submit" disabled={working || !data?.commodities.length || !data?.seasons.length}>{working ? 'Submitting…' : 'Submit harvest'}</button>
            {data && !data.seasons.length && <p className="form-warning">No season includes today's date. Ask the administrator to configure the current season in “Seasons & price guides”.</p>}
          </form>
        </section>
        <section className="panel">
          <PanelHeading title="Record a partial sale" subtitle="Record the real quantity and price as each sale happens" />
          <form className="stack-form" onSubmit={submitSale}>
            <label>Verified harvest lot<select required value={saleHarvestId} onChange={(event) => setSaleHarvestId(event.target.value)}><option value="">Select a harvest with inventory</option>{data?.harvests.filter((item) => item.verification_status === 'VERIFIED' && Number(item.remaining_quantity_kg ?? 0) > 0).map((item) => <option value={item.harvest_id} key={item.harvest_id}>#{item.harvest_id} · {item.commodity_name} · {number(item.remaining_quantity_kg)} kg remaining</option>)}</select></label>
            <div className="form-two-col">
              <label>Quantity sold (kg)<input type="number" min="0.01" max={remainingForSale || undefined} step="0.01" required value={saleQuantity} onChange={(event) => setSaleQuantity(event.target.value)} /></label>
              <label>Actual sale price (RWF/kg)<input type="number" min="0.01" step="0.01" required value={salePrice} onChange={(event) => setSalePrice(event.target.value)} /></label>
            </div>
            <div className="form-hint"><Coins size={16} />Sale proceeds: <strong>{money(Number(saleQuantity || 0) * Number(salePrice || 0))} RWF</strong>. Actual prices can change with costs, buyers, and market conditions.</div>
            <button className="button button-primary" type="submit" disabled={working || !saleHarvestId}>{working ? 'Recording…' : 'Record sale'}</button>
            {!data?.harvests.some((item) => item.verification_status === 'VERIFIED' && Number(item.remaining_quantity_kg ?? 0) > 0) && <p className="form-warning">Sales can be recorded after an officer verifies a harvest.</p>}
          </form>
          <PanelHeading title="Price guidance" subtitle="Reference information, not the farmer's sale price" />
          <div className="journey-list">
            <JourneyStep number="01" title="Compare references" text="See the latest local WFP quote and any administrator-agreed range before setting a listing price." />
            <JourneyStep number="02" title="Record harvest quantity" text="The displayed expected amount is quantity multiplied by your listing price per kg." />
            <JourneyStep number="03" title="Record each sale" text="Sell portions at different prices over time; the database keeps remaining stock and gross receipts." />
          </div>
        </section>
      </div>
      <section className="panel">
        <PanelHeading title="Harvest inventory" subtitle="Sold quantities, remaining stock, actual receipts and verification state" />
        <HarvestTable rows={data?.harvests ?? []} empty="No harvest records are linked to your account." />
      </section>
      <section className="panel">
        <PanelHeading title="Sales history" subtitle="Every sale receipt remains linked to its harvest lot" />
        <SalesTable rows={data?.sales ?? []} />
      </section>
    </>
  )
}

function LoansPage({
  loans,
  dashboard,
  commodities,
  working,
  onApply,
}: {
  loans: Loan[]
  dashboard: FarmerDashboard
  commodities: HarvestOptions['commodities']
  working: boolean
  onApply: (body: Record<string, unknown>) => Promise<void>
}) {
  const [requestAmount, setRequestAmount] = useState('')
  const [repaymentTerm, setRepaymentTerm] = useState('12')
  const recommendedRate = Number(
    dashboard?.credit_profile?.recommended_interest_rate_pct ?? 0,
  )
  const estimatedInstallment = requestAmount
    ? Number(requestAmount) * (1 + recommendedRate / 100) / Number(repaymentTerm)
    : null

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    void onApply({
      amount: form.get('amount'),
      purpose: form.get('purpose'),
      target_commodity_id: form.get('target_commodity_id'),
      repayment_term_months: form.get('repayment_term_months'),
    })
    event.currentTarget.reset()
    setRequestAmount('')
    setRepaymentTerm('12')
  }

  return (
    <>
      <PageTitle eyebrow="RESPONSIBLE CREDIT" title="Loan applications" subtitle="Explain the planned use and crop so staff can assess your request alongside verified harvests, actual sales and repayment receipts." />
      <div className="metrics-grid metrics-three">
        <MetricCard icon={ShieldCheck} label="Repayment profile score" value={number(dashboard?.credit_profile?.credit_score)} detail={`${number(dashboard?.credit_profile?.on_time_installments)} on-time · ${number(dashboard?.credit_profile?.late_installments)} late · ${number(dashboard?.credit_profile?.defaulted_installments)} defaulted installments`} tone="green" />
        <MetricCard icon={Activity} label="Active requests" value={number(dashboard?.active_loan_count)} detail={`${money(dashboard?.active_loan_amount)} requested`} tone="blue" />
        <MetricCard icon={HandCoins} label="Current loan ceiling" value={dashboard?.max_loan == null ? 'Not available' : money(dashboard.max_loan)} detail="PL/SQL BR3 limit from two latest seasons' benchmarked harvests" tone="gold" />
      </div>
      <div className="dashboard-grid">
        <section className="panel">
          <PanelHeading title="Start an application" subtitle="The PL/SQL cap remains the hard limit; staff make the governed decision" />
          {dashboard?.max_loan == null && <div className="alert alert-warning">A loan ceiling is not available yet. Two configured seasons of benchmarked harvest history are required.</div>}
          <form className="stack-form" onSubmit={submit}>
            <label>Requested amount (RWF)<input name="amount" type="number" min="0.01" step="0.01" required placeholder="Enter amount" value={requestAmount} onChange={(event) => setRequestAmount(event.target.value)} /></label>
            <label>Repayment term<select name="repayment_term_months" value={repaymentTerm} onChange={(event) => setRepaymentTerm(event.target.value)}>{[3, 6, 9, 12, 18, 24, 36].map((months) => <option value={months} key={months}>{months} months</option>)}</select></label>
            <label>What will the loan fund?<textarea name="purpose" minLength={10} maxLength={1000} required placeholder="For example: seed, fertilizer, and land preparation for the next bean season." /></label>
            <label>Crop planned for the next season<select name="target_commodity_id" required defaultValue=""><option value="" disabled>Select a comparable crop</option>{commodities.map((item) => <option value={item.commodity_id} key={item.commodity_id}>{item.commodity_name}</option>)}</select></label>
            <div className="form-hint"><ShieldCheck size={16} />Recommended rate: {number(dashboard?.credit_profile?.recommended_interest_rate_pct)}%. PL/SQL calculates the final rate from repayment history, with a configurable cap no higher than 15%.</div>
            {estimatedInstallment !== null && <div className="form-hint"><Coins size={16} />Estimated installment: {money(estimatedInstallment)} RWF × {repaymentTerm} months. This uses flat interest and is recalculated by the database.</div>}
            <div className="form-hint"><ShieldCheck size={16} />Receipts recorded: {money(dashboard?.total_repaid)} RWF · credit score is a transparent rules-based prototype, not a machine-learning or real lending decision.</div>
            <button className="button button-primary" type="submit" disabled={working || dashboard?.max_loan == null}>{working ? 'Submitting…' : 'Submit application'}</button>
          </form>
        </section>
        <section className="panel">
          <PanelHeading title="Application process" subtitle="Clear responsibility at every stage" />
          <div className="journey-list">
            <JourneyStep number="01" title="Farmer submits request" text="The linked farmer account and active status are verified." />
            <JourneyStep number="02" title="Officer reviews" text="A Market Officer approves or rejects the pending request." />
            <JourneyStep number="03" title="Admin disburses" text="A System Admin records the disbursement of an approved loan." />
            <JourneyStep number="04" title="Payments are receipted" text="Staff can record payment receipts against a disbursed loan." />
          </div>
        </section>
      </div>
      <section className="panel">
        <PanelHeading title="My loan history" subtitle="Status is driven by the Oracle workflow" />
        <LoanTable rows={loans} empty="No loan applications are linked to your account." />
      </section>
      <section className="panel">
        <PanelHeading title="Repayment schedule" subtitle="Installments are allocated to the earliest outstanding due date" />
        <div className="table-scroll"><table><thead><tr><th>Loan</th><th>Installment</th><th>Due</th><th>Expected</th><th>Paid</th><th>Remaining</th><th>Status</th></tr></thead><tbody>
          {(dashboard?.repayment_schedule ?? []).map((installment) => <tr key={`${installment.loan_id}-${installment.installment_number}`}><td>#{installment.loan_id}</td><td>{installment.installment_number}</td><td>{day(installment.due_date)}</td><td>{money(installment.expected_amount)}</td><td>{money(installment.amount_paid)}</td><td>{money(installment.outstanding_amount)}</td><td><StatusPill value={installment.installment_status} /></td></tr>)}
          {(dashboard?.repayment_schedule ?? []).length === 0 && <tr><td colSpan={7} className="empty-cell">No repayment schedule is available yet.</td></tr>}
        </tbody></table></div>
      </section>
    </>
  )
}

function QueuePage({
  queue,
  working,
  onReviewLoan,
  onVerifyHarvest,
}: {
  queue: OfficerDashboard
  working: boolean
  onReviewLoan: (loanId: number, decision: 'APPROVED' | 'REJECTED') => Promise<void>
  onVerifyHarvest: (harvestId: number, decision: 'VERIFIED' | 'REJECTED') => Promise<void>
}) {
  return (
    <>
      <PageTitle eyebrow="MARKET OFFICER WORKSPACE" title="Review work queue" subtitle="Review loan applications and verify farmer harvest records. All decisions are checked and audited by Oracle." />
      <div className="metrics-grid metrics-three">
        <MetricCard icon={HandCoins} label="Pending loans" value={number(queue?.loan_summary?.pending_loan_count)} detail={`${money(queue?.loan_summary?.pending_loan_amount)} requested`} tone="blue" />
        <MetricCard icon={Wheat} label="Pending harvests" value={queue?.pending_harvests?.length ?? 0} detail="Awaiting verification" tone="gold" />
        <MetricCard icon={Search} label="Flagged harvests" value={queue?.flagged_harvests?.length ?? 0} detail="Outside the benchmark tolerance" tone="purple" />
      </div>
      <section className="panel">
        <PanelHeading title="Loan decisions" subtitle="Only PENDING applications can be reviewed" />
        <div className="queue-list">
          {(queue?.pending_loans ?? []).map((loan) => (
            <div className="queue-card" key={loan.loan_id}>
              <div className="queue-icon loan-icon"><HandCoins size={19} /></div>
              <div className="queue-main"><strong>Loan #{loan.loan_id} · {loan.farmer_name}</strong><span>{money(loan.amount)} requested · {number(loan.interest_rate)}% · {loan.target_commodity_name ?? 'Crop not specified'} · Applied {day(loan.applied_at)}</span><small>{loan.loan_purpose || 'Purpose not supplied'}</small></div>
              <div className="queue-actions"><button className="button button-small button-outline" disabled={working} onClick={() => onReviewLoan(loan.loan_id, 'REJECTED')}>Reject</button><button className="button button-small button-primary" disabled={working} onClick={() => onReviewLoan(loan.loan_id, 'APPROVED')}><Check size={15} /> Approve</button></div>
            </div>
          ))}
          {!queue?.pending_loans?.length && <EmptyRows text="All loan applications have been reviewed." />}
        </div>
      </section>
      <section className="panel">
        <PanelHeading title="Harvest verification" subtitle="Verify WFP-benchmarked submissions or reject inaccurate records" />
        <div className="queue-list">
          {(queue?.pending_harvests ?? []).map((harvest) => (
            <div className="queue-card" key={harvest.harvest_id}>
              <div className="queue-icon harvest-icon"><Wheat size={19} /></div>
              <div className="queue-main"><strong>Harvest #{harvest.harvest_id} · {harvest.farmer_name}</strong><span>{harvest.commodity_name} · {number(harvest.quantity_kg)} kg · Listed {money(harvest.listing_price)}/kg · WFP {money(harvest.wfp_benchmark_price)}/kg</span></div>
              <div className="queue-actions"><button className="button button-small button-outline" disabled={working} onClick={() => onVerifyHarvest(harvest.harvest_id, 'REJECTED')}>Reject</button><button className="button button-small button-primary" disabled={working} onClick={() => onVerifyHarvest(harvest.harvest_id, 'VERIFIED')}><BadgeCheck size={15} /> Verify</button></div>
            </div>
          ))}
          {!queue?.pending_harvests?.length && <EmptyRows text="No harvests are awaiting verification." />}
        </div>
      </section>
      <section className="panel">
        <PanelHeading title="Price deviation watch" subtitle="Flagged records remain visible for follow-up" />
        <HarvestTable rows={queue?.flagged_harvests ?? []} empty="No flagged harvests are currently recorded." />
      </section>
    </>
  )
}

function DisbursePage({
  loans,
  working,
  onDisburse,
}: {
  loans: Loan[]
  working: boolean
  onDisburse: (loanId: number) => Promise<void>
}) {
  return (
    <>
      <PageTitle eyebrow="SYSTEM ADMIN WORKSPACE" title="Loan disbursement" subtitle="Approved loans require a separate administrator disbursement action before repayments can be recorded." />
      <section className="panel">
        <PanelHeading title="Approved and ready" subtitle="Only loans approved by a Market Officer can be disbursed" />
        <div className="queue-list">
          {loans.map((loan) => (
            <div className="queue-card" key={loan.loan_id}>
              <div className="queue-icon loan-icon"><Coins size={19} /></div>
              <div className="queue-main"><strong>Loan #{loan.loan_id} · {loan.farmer_name}</strong><span>{money(loan.amount)} · {number(loan.interest_rate)}% · Approved {day(loan.approved_at)}</span></div>
              <button className="button button-small button-primary" disabled={working} onClick={() => onDisburse(loan.loan_id)}><ArrowDownToLine size={15} /> Mark disbursed</button>
            </div>
          ))}
          {!loans.length && <EmptyRows text="No approved loans are waiting for disbursement." />}
        </div>
      </section>
      <div className="notice-card"><ShieldCheck size={19} /><div><strong>Governed state change</strong><span>The database only permits APPROVED → DISBURSED for an authenticated SYSTEM_ADMIN session. The change is captured by the loan audit trigger.</span></div></div>
    </>
  )
}

function PeoplePage({
  users,
  options,
  working,
  onCreateUser,
  onCreateFarmer,
  onUpdate,
}: {
  users: AdminUser[]
  options: AdminOptions | null
  working: boolean
  onCreateUser: (body: Record<string, unknown>) => Promise<void>
  onCreateFarmer: (body: Record<string, unknown>) => Promise<void>
  onUpdate: (appUserId: number, body: Record<string, unknown>) => Promise<void>
}) {
  const [createMode, setCreateMode] = useState<'farmer' | 'staff'>('farmer')

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    if (createMode === 'farmer') {
      void onCreateFarmer({
        name: form.get('name'),
        district_id: form.get('district_id'),
        username: form.get('username'),
        password: form.get('password'),
        password_confirm: form.get('password_confirm'),
      })
    } else {
      const roleName = String(form.get('role_name'))
      const farmerId = form.get('farmer_id')
      void onCreateUser({
        username: form.get('username'),
        password: form.get('password'),
        role_name: roleName,
        farmer_id: roleName === 'FARMER' ? farmerId : null,
      })
    }
    event.currentTarget.reset()
  }

  return (
    <>
      <PageTitle eyebrow="ACCESS MANAGEMENT" title="People & access" subtitle="Create farmer accounts, provision staff roles and activate or suspend application logins." />
      <div className="dashboard-grid">
        <section className="panel">
          <PanelHeading title="Create an account" subtitle="Passwords are hashed on the server before Oracle receives them" />
          <div className="segmented-control">
            <button className={createMode === 'farmer' ? 'segment-active' : ''} onClick={() => setCreateMode('farmer')}>New farmer</button>
            <button className={createMode === 'staff' ? 'segment-active' : ''} onClick={() => setCreateMode('staff')}>Existing record</button>
          </div>
          <form className="stack-form" onSubmit={submit}>
            {createMode === 'farmer' ? (
              <>
                <label>Farmer display name<input name="name" required maxLength={200} placeholder="Name for this demo account" /></label>
                <label>District<select name="district_id" required defaultValue=""><option value="" disabled>Select district</option>{options?.districts.map((district) => <option value={district.district_id} key={district.district_id}>{district.district_name}</option>)}</select></label>
                <label>Username<input name="username" required minLength={3} maxLength={100} pattern="[A-Za-z0-9._-]+" placeholder="e.g. demo_farmer_02" /></label>
                <label>Temporary password<input name="password" type="password" required minLength={12} autoComplete="new-password" /></label>
                <label>Confirm password<input name="password_confirm" type="password" required minLength={12} autoComplete="new-password" /></label>
                <button className="button button-primary" type="submit" disabled={working || !options?.districts.length}>Create farmer & login</button>
                <p className="fine-print">Use clearly labeled synthetic demo identities; this creates a farmer record and linked FARMER login.</p>
              </>
            ) : (
              <>
                <label>Application role<select name="role_name" defaultValue="MARKET_OFFICER"><option value="MARKET_OFFICER">Market Officer</option><option value="SYSTEM_ADMIN">System Admin</option><option value="FARMER">Farmer with an existing record</option></select></label>
                <label>Existing active farmer record<select name="farmer_id" defaultValue=""><option value="">Not applicable to staff</option>{options?.farmers_without_login.map((farmer) => <option value={farmer.farmer_id} key={farmer.farmer_id}>{farmer.name} · {farmer.district_name ?? 'No district'} (#{farmer.farmer_id})</option>)}</select></label>
                <label>Username<input name="username" required minLength={3} maxLength={100} pattern="[A-Za-z0-9._-]+" placeholder="e.g. demo_officer" /></label>
                <label>Temporary password<input name="password" type="password" required minLength={12} autoComplete="new-password" /></label>
                <button className="button button-primary" type="submit" disabled={working}>Create application login</button>
                <p className="fine-print">New farmer identities must be created with the “New farmer” option to maintain a linked profile.</p>
              </>
            )}
          </form>
        </section>
        <section className="panel">
          <PanelHeading title="Access safeguards" subtitle="Database-backed role controls" />
          <div className="safeguard-list">
            <div><ShieldCheck size={18} /><span><strong>App-level RBAC</strong><small>Each API checks the active database role.</small></span></div>
            <div><Database size={18} /><span><strong>PL/SQL authorization</strong><small>Write packages enforce the role again in Oracle.</small></span></div>
            <div><BadgeCheck size={18} /><span><strong>Audited administration</strong><small>Account and role changes create audit events.</small></span></div>
            <div><LogOut size={18} /><span><strong>Session revocation</strong><small>Deactivating a user revokes active sessions.</small></span></div>
          </div>
          <div className="notice-card"><CircleHelp size={18} /><div><strong>Protect the last admin</strong><span>The database prevents deactivating the only active System Admin account.</span></div></div>
        </section>
      </div>
      <section className="panel">
        <PanelHeading title="Application accounts" subtitle={`${users.length} accounts shown · recent 200`} />
        <div className="table-scroll"><table><thead><tr><th>Account</th><th>Farmer link</th><th>Role assignment</th><th>Status</th><th>Access</th></tr></thead>
          <tbody>{users.map((user) => {
            const rolesText = user.roles ?? ''
            return <tr key={user.app_user_id}>
              <td><strong>{user.username}</strong><small className="cell-sub">Created {day(user.created_at)}</small></td>
              <td>{user.farmer_id ? `Farmer #${user.farmer_id}` : 'Staff account'}</td>
              <td><span className="role-list">{rolesText || 'No role'}</span><div className="role-actions">{(['MARKET_OFFICER', 'SYSTEM_ADMIN', 'FARMER'] as const).map((roleName) => {
                const hasRole = rolesText.includes(roleName)
                const activeRole = hasRole && !rolesText.includes(`${roleName} (inactive)`)
                return <button key={roleName} className={`role-chip ${activeRole ? 'role-chip-on' : ''}`} onClick={() => onUpdate(user.app_user_id, { role_name: roleName, is_active: activeRole ? 'N' : 'Y' })} disabled={working} title={`${activeRole ? 'Disable' : 'Enable'} ${humanRole(roleName)}`}>{activeRole ? '−' : '+'} {humanRole(roleName)}</button>
              })}</div></td>
              <td><span className={`pill ${user.status === 'ACTIVE' ? 'pill-success' : 'pill-danger'}`}><i />{user.status}</span></td>
              <td>
                <div className="role-actions">
                  <button className="button button-small button-outline" disabled={working || (user.status === 'ACTIVE' && user.roles?.includes('SYSTEM_ADMIN') && users.filter((item) => item.status === 'ACTIVE' && item.roles?.includes('SYSTEM_ADMIN')).length <= 1)} onClick={() => onUpdate(user.app_user_id, { status: user.status === 'ACTIVE' ? 'INACTIVE' : 'ACTIVE' })}>{user.status === 'ACTIVE' ? 'Suspend' : 'Activate'}</button>
                  <button className="button button-small button-outline" disabled={working} onClick={() => {
                    const password = window.prompt('Enter a new temporary password (at least 12 characters).')
                    if (password) void onUpdate(user.app_user_id, { password })
                  }}>Reset password</button>
                </div>
              </td>
            </tr>
          })}</tbody>
        </table>{!users.length && <EmptyRows text="No application accounts were found." />}</div>
      </section>
    </>
  )
}

function AdminPoliciesPage({
  options,
  working,
  onCreateSeason,
  onRenameSeason,
  onSetPricePolicy,
  onSetCreditRiskPolicy,
}: {
  options: AdminOptions | null
  working: boolean
  onCreateSeason: (body: Record<string, unknown>) => Promise<void>
  onRenameSeason: (oldCode: string, newCode: string) => Promise<void>
  onSetPricePolicy: (body: Record<string, unknown>) => Promise<void>
  onSetCreditRiskPolicy: (body: Record<string, unknown>) => Promise<void>
}) {
  const [commodityId, setCommodityId] = useState(
    String(options?.commodities[0]?.commodity_id ?? ''),
  )
  const selectedCommodity = options?.commodities.find(
    (item) => String(item.commodity_id) === commodityId,
  )
  const [minimum, setMinimum] = useState(String(selectedCommodity?.minimum_price_rwf ?? ''))
  const [agreed, setAgreed] = useState(String(selectedCommodity?.agreed_price_rwf ?? ''))
  const [maximum, setMaximum] = useState(String(selectedCommodity?.maximum_price_rwf ?? ''))

  function chooseCommodity(value: string) {
    const item = options?.commodities.find(
      (commodity) => String(commodity.commodity_id) === value,
    )
    setCommodityId(value)
    setMinimum(String(item?.minimum_price_rwf ?? ''))
    setAgreed(String(item?.agreed_price_rwf ?? ''))
    setMaximum(String(item?.maximum_price_rwf ?? ''))
  }

  function createSeason(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    void onCreateSeason({
      season_code: form.get('season_code'),
      start_date: form.get('start_date'),
      end_date: form.get('end_date'),
    })
  }

  function savePricePolicy(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    void onSetPricePolicy({
      commodity_id: commodityId,
      minimum_price_rwf: minimum,
      agreed_price_rwf: agreed,
      maximum_price_rwf: maximum,
    })
  }

  function saveCreditRiskPolicy(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    void onSetCreditRiskPolicy({
      base_interest_rate_pct: form.get('base_interest_rate_pct'),
      late_payment_premium_pct: form.get('late_payment_premium_pct'),
      default_premium_pct: form.get('default_premium_pct'),
      maximum_interest_rate_pct: form.get('maximum_interest_rate_pct'),
      grace_period_days: form.get('grace_period_days'),
    })
  }

  return (
    <>
      <PageTitle eyebrow="ADMINISTRATOR CONTROLS" title="Seasons, prices & credit rules" subtitle="Configure harvest seasons, transparent commodity guidance, and the explainable repayment-history policy." />
      <div className="dashboard-grid">
        <section className="panel">
          <PanelHeading title="Configure a harvest season" subtitle="A season is selectable when today's date is inside its configured range" />
          <form className="stack-form" onSubmit={createSeason}>
            <label>Season code<input name="season_code" maxLength={20} pattern="[A-Za-z0-9._-]+" required placeholder="e.g. 2026B" /></label>
            <label>Start date<input name="start_date" type="date" required /></label>
            <label>End date<input name="end_date" type="date" required /></label>
            <button className="button button-primary" type="submit" disabled={working}>Create season</button>
          </form>
          <div className="table-scroll"><table><thead><tr><th>Season</th><th>Start</th><th>End</th><th>Actions</th></tr></thead><tbody>
            {(options?.seasons ?? []).map((season) => <tr key={season.season_code}><td><strong>{season.season_code}</strong></td><td>{day(season.season_start_date)}</td><td>{day(season.season_end_date)}</td><td><button className="button button-small button-outline" disabled={working} onClick={() => {
              const nextCode = window.prompt('Enter the professional season code (up to 20 letters, numbers, dots, underscores or hyphens).', season.season_code)
              if (nextCode && nextCode.trim() !== season.season_code) void onRenameSeason(season.season_code, nextCode.trim())
            }}>Rename code</button></td></tr>)}
          </tbody></table>{!options?.seasons.length && <EmptyRows text="No configured seasons." />}</div>
        </section>
        <section className="panel">
          <PanelHeading title="Publish an agreed price band" subtitle="Set the administration's reference range and central guidance price" />
          <form className="stack-form" onSubmit={savePricePolicy}>
            <label>Comparable commodity<select value={commodityId} onChange={(event) => chooseCommodity(event.target.value)} required><option value="" disabled>Select commodity</option>{options?.commodities.map((item) => <option value={item.commodity_id} key={item.commodity_id}>{item.commodity_name} · {item.unit}</option>)}</select></label>
            <div className="form-two-col">
              <label>Minimum (RWF/kg)<input type="number" min="0.01" step="0.01" value={minimum} onChange={(event) => setMinimum(event.target.value)} required /></label>
              <label>Agreed reference (RWF/kg)<input type="number" min="0.01" step="0.01" value={agreed} onChange={(event) => setAgreed(event.target.value)} required /></label>
            </div>
            <label>Maximum (RWF/kg)<input type="number" min="0.01" step="0.01" value={maximum} onChange={(event) => setMaximum(event.target.value)} required /></label>
            <button className="button button-primary" type="submit" disabled={working || !commodityId}>Save price guide</button>
          </form>
          <div className="notice-card"><ShieldCheck size={18} /><div><strong>Evidence and policy stay distinct</strong><span>Farmers see the latest local WFP quote alongside this admin-set range. Listing prices are checked against the configured range. Sale receipts record the price actually received, which can vary with costs, buyers, and timing.</span></div></div>
        </section>
      </div>
      <section className="panel">
        <PanelHeading title="Commodity price guides" subtitle="Current admin policy and last update" />
        <div className="table-scroll"><table><thead><tr><th>Commodity</th><th>Minimum</th><th>Agreed</th><th>Maximum</th><th>Updated by</th></tr></thead><tbody>
          {(options?.commodities ?? []).filter((item) => item.agreed_price_rwf != null).map((item) => <tr key={item.commodity_id}><td><strong>{item.commodity_name}</strong></td><td>{money(item.minimum_price_rwf)}</td><td>{money(item.agreed_price_rwf)}</td><td>{money(item.maximum_price_rwf)}</td><td>{item.updated_by ?? '—'} · {day(item.updated_at)}</td></tr>)}
        </tbody></table>{!options?.commodities.some((item) => item.agreed_price_rwf != null) && <EmptyRows text="No admin-set price ranges yet; the existing WFP tolerance remains active." />}</div>
      </section>
      <section className="panel">
        <PanelHeading title="Configure repayment-history credit rules" subtitle="PL/SQL applies these settings consistently to future applications" />
        <form className="stack-form" onSubmit={saveCreditRiskPolicy}>
          <div className="form-two-col">
            <label>Base interest rate (%)<input name="base_interest_rate_pct" type="number" min="0" max="15" step="0.01" required defaultValue={options?.credit_risk_policy?.base_interest_rate_pct ?? 8} /></label>
            <label>Premium per late installment (%)<input name="late_payment_premium_pct" type="number" min="0" max="15" step="0.01" required defaultValue={options?.credit_risk_policy?.late_payment_premium_pct ?? 0.5} /></label>
          </div>
          <div className="form-two-col">
            <label>Premium per defaulted installment (%)<input name="default_premium_pct" type="number" min="0" max="15" step="0.01" required defaultValue={options?.credit_risk_policy?.default_premium_pct ?? 2} /></label>
            <label>Maximum interest rate (%)<input name="maximum_interest_rate_pct" type="number" min="0" max="15" step="0.01" required defaultValue={options?.credit_risk_policy?.maximum_interest_rate_pct ?? 15} /></label>
          </div>
          <label>Grace period before default (days)<input name="grace_period_days" type="number" min="0" max="180" step="1" required defaultValue={options?.credit_risk_policy?.grace_period_days ?? 30} /></label>
          <button className="button button-primary" type="submit" disabled={working}>Save credit-risk policy</button>
        </form>
        <div className="notice-card"><ShieldCheck size={18} /><div><strong>Transparent prototype rules</strong><span>Credit score starts at 650, then changes by +10 for each on-time installment, −15 for each late installment, and −50 for each installment unpaid beyond the grace period. The loan rate adds configured late/default premiums to the base and never exceeds the configured cap (at most 15%). This is not a machine-learning or real lending decision.</span></div></div>
      </section>
    </>
  )
}

function RepaymentsPage({
  loans,
  working,
  onRecord,
}: {
  loans: DisbursedLoan[]
  working: boolean
  onRecord: (body: Record<string, unknown>) => Promise<void>
}) {
  function submit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    void onRecord({
      loan_id: form.get('loan_id'),
      amount_paid: form.get('amount_paid'),
      payment_date: form.get('payment_date'),
    })
    event.currentTarget.reset()
  }

  return (
    <>
      <PageTitle eyebrow="PAYMENT OPERATIONS" title="Record a repayment" subtitle="Record a payment receipt against a disbursed loan. Oracle validates the loan state and writes an immutable audit event." />
      <div className="dashboard-grid">
        <section className="panel">
          <PanelHeading title="New payment receipt" subtitle="No direct table writes; payment is posted through AGRIFIN_WORKFLOW_PKG" />
          <form className="stack-form" onSubmit={submit}>
            <label>Disbursed loan<select name="loan_id" required defaultValue=""><option value="" disabled>Select a loan</option>{loans.map((loan) => <option value={loan.loan_id} key={loan.loan_id}>#{loan.loan_id} · {loan.farmer_name} · {money(loan.amount)}</option>)}</select></label>
            <label>Amount received (RWF)<input name="amount_paid" type="number" min="0.01" step="0.01" required placeholder="Enter amount" /></label>
            <label>Payment date<input name="payment_date" type="date" required /></label>
            <button className="button button-primary" type="submit" disabled={working || !loans.length}>{working ? 'Recording…' : 'Record payment receipt'}</button>
            {!loans.length && <p className="form-warning">There are no DISBURSED loans available for payment entry.</p>}
          </form>
        </section>
        <section className="panel">
          <PanelHeading title="Reporting limitation" subtitle="Keep financial figures honest" />
          <div className="notice-card"><CircleHelp size={19} /><div><strong>Receipts are not a balance calculation</strong><span>The current schema has no repayment schedule, compounding policy, fees or principal/interest allocation. The portal records dated amounts and reports cumulative receipts; it does not invent an outstanding balance or reject a payment using an unsupported interest formula.</span></div></div>
          <div className="repayment-total"><span>Eligible disbursed loans</span><strong>{loans.length}</strong></div>
        </section>
      </div>
    </>
  )
}

function ReportsPage() {
  const reports = [
    { key: 'harvests', label: 'Harvest report', description: 'Quantities, benchmark prices, partial sales, inventory and review status', icon: Wheat },
    { key: 'sales', label: 'Sales report', description: 'Each partial sale with quantity, actual price per kg and gross proceeds', icon: ShoppingBag },
    { key: 'loans', label: 'Loan report', description: 'Applications, rates, decisions and lifecycle status', icon: HandCoins },
    { key: 'repayments', label: 'Repayment report', description: 'Recorded payment receipts by loan', icon: Coins },
  ]
  return (
    <>
      <PageTitle eyebrow="REPORTING" title="Reports & exports" subtitle="Download current Oracle-backed CSV extracts. Farmer exports are limited to the signed-in farmer; staff exports cover the portfolio." />
      <div className="report-grid">
        {reports.map(({ key, label, description, icon: Icon }) => (
          <article className="report-card" key={key}>
            <div className="report-icon"><Icon size={20} /></div>
            <h2>{label}</h2><p>{description}</p>
            <a className="button button-outline" href={`/api/v1/reports/${key}.csv`}><ArrowDownToLine size={16} />Download CSV</a>
          </article>
        ))}
      </div>
      <div className="notice-card"><ShieldCheck size={19} /><div><strong>Private, scoped exports</strong><span>Responses are marked private and non-cacheable. Text values that could execute as spreadsheet formulas are escaped.</span></div></div>
    </>
  )
}

function AssistantPage({
  question,
  answer,
  working,
  onQuestionChange,
  onSubmit,
}: {
  question: string
  answer: string
  working: boolean
  onQuestionChange: (value: string) => void
  onSubmit: (event: FormEvent<HTMLFormElement>) => void
}) {
  return (
    <>
      <PageTitle eyebrow="AGRIFIN AI" title="Ask the assistant" subtitle="Ask about records in the connected Oracle schema. Staff questions use the configured schema; farmer questions stay limited to your records." />
      <div className="assistant-layout">
        <section className="assistant-card">
          <div className="assistant-header"><div className="assistant-avatar"><MessageCircle size={20} /></div><div><strong>AgriFin assistant</strong><span><i /> Online · local model</span></div><span className="private-badge"><ShieldCheck size={14} /> Private session</span></div>
          <div className="assistant-conversation">
            <div className="assistant-message assistant-message-bot"><span className="bot-label">AGRIFIN ASSISTANT</span><p>Hi {question ? '' : 'there'}! I can help answer questions about records in the connected database, including AgriFin data. What would you like to know?</p></div>
            {answer && <><div className="assistant-message assistant-message-user"><p>{question}</p></div><div className="assistant-message assistant-message-bot"><span className="bot-label">AGRIFIN ASSISTANT</span><p>{answer}</p></div></>}
            {working && <div className="assistant-thinking"><span /><span /><span /> Checking the authorized project context…</div>}
          </div>
          <form className="assistant-input" onSubmit={onSubmit}>
            <textarea value={question} onChange={(event) => onQuestionChange(event.target.value)} maxLength={1000} rows={2} placeholder="Ask a question about AgriFin…" required />
            <div><small>{question.length}/1000 · Responses may take several seconds when the local model is used.</small><button type="submit" className="button button-primary" disabled={working || !question.trim()}>{working ? 'Thinking…' : 'Ask'} <ArrowRight size={16} /></button></div>
          </form>
        </section>
        <aside className="assistant-aside">
          <div className="panel"><PanelHeading title="Try asking" subtitle="Questions grounded in database records" /><div className="suggestion-list"><Suggestion text="How is my loan cap calculated?" onClick={onQuestionChange} /><Suggestion text="What should I know before applying?" onClick={onQuestionChange} /><Suggestion text="How have maize prices changed?" onClick={onQuestionChange} /></div></div>
          <div className="notice-card"><ShieldCheck size={18} /><div><strong>Role-scoped context</strong><span>Farmer questions use only the signed-in farmer’s data. Staff analysis uses read-only queries across the configured schema.</span></div></div>
        </aside>
      </div>
    </>
  )
}

function Suggestion({ text, onClick }: { text: string; onClick: (value: string) => void }) {
  return <button className="suggestion" onClick={() => onClick(text)}>{text}<ArrowRight size={15} /></button>
}

function SeasonPerformanceChart({ rows }: { rows: SeasonPerformance[] }) {
  if (!rows.length) {
    return <div className="insight-empty"><Activity size={19} /><span>Season performance will appear when harvests are recorded.</span></div>
  }

  const maximumHarvest = Math.max(
    ...rows.map((row) => Number(row.harvested_quantity_kg) || 0),
    1,
  )
  const sequenceByYear = new Map<string, number>()
  const seasonLabels = rows.map((row) => {
    const year = row.season_start_date.slice(0, 4)
    const sequence = (sequenceByYear.get(year) ?? 0) + 1
    sequenceByYear.set(year, sequence)
    return /^(DEMO|PROFILE)-/i.test(row.season_code)
      ? `${year} · Season ${sequence}`
      : row.season_code
  })

  return (
    <div className="season-chart">
      {rows.map((row, index) => {
        const harvested = Math.max(Number(row.harvested_quantity_kg) || 0, 0)
        const sold = Math.min(Math.max(Number(row.sold_quantity_kg) || 0, 0), harvested)
        const harvestWidth = Math.max((harvested / maximumHarvest) * 100, harvested ? 2 : 0)
        const soldWidth = harvested ? (sold / harvested) * 100 : 0
        const label = seasonLabels[index] ?? row.season_code
        return (
          <div className="season-chart-row" key={row.season_code}>
            <div className="season-chart-label"><strong>{label}</strong><small>{day(row.season_start_date)}</small></div>
            <div className="season-chart-track" role="img" aria-label={`${label}: ${number(row.harvested_quantity_kg)} kilograms harvested, ${number(row.sold_quantity_kg)} kilograms sold`}>
              <span className="season-chart-harvested" style={{ width: `${harvestWidth}%` }}>
                <span className="season-chart-sold" style={{ width: `${soldWidth}%` }} />
              </span>
            </div>
            <div className="season-chart-values"><strong>{number(row.harvested_quantity_kg)} kg</strong><small>{number(row.sold_quantity_kg)} sold</small></div>
          </div>
        )
      })}
    </div>
  )
}

function MetricCard({
  icon: Icon,
  label,
  value,
  detail,
  tone,
}: {
  icon: LucideIcon
  label: string
  value: string | number
  detail: string
  tone: 'green' | 'blue' | 'gold' | 'purple'
}) {
  return <article className="metric-card"><div className={`metric-icon metric-${tone}`}><Icon size={19} strokeWidth={1.9} /></div><span className="metric-label">{label}</span><strong className="metric-value">{value}</strong><span className="metric-detail">{detail}</span></article>
}

function PageTitle({ eyebrow, title, subtitle }: { eyebrow: string; title: string; subtitle: string }) {
  return <div className="page-title"><span className="eyebrow">{eyebrow}</span><h1>{title}</h1><p className="muted">{subtitle}</p></div>
}

function PanelHeading({
  title,
  subtitle,
  action,
  onAction,
}: {
  title: string
  subtitle: string
  action?: string
  onAction?: () => void
}) {
  return <div className="panel-heading"><div><h2>{title}</h2><p>{subtitle}</p></div>{action && onAction && <button className="text-button" onClick={onAction}>{action}<ArrowRight size={15} /></button>}</div>
}

function HarvestTable({ rows, empty }: { rows: Harvest[]; empty: string }) {
  return <div className="table-scroll"><table><thead><tr><th>Commodity</th><th>Harvest date</th><th>Total</th><th>Sold</th><th>Remaining</th><th>Gross proceeds</th><th>Listing / WFP</th><th>Review status</th></tr></thead>
    <tbody>{rows.map((row) => <tr key={row.harvest_id}><td><strong>{row.commodity_name}</strong>{row.farmer_name && <small className="cell-sub">{row.farmer_name}</small>}</td><td>{day(row.harvest_date)}</td><td>{number(row.quantity_kg)} kg</td><td>{number(row.sold_quantity_kg)} kg</td><td>{number(row.remaining_quantity_kg ?? row.quantity_kg)} kg</td><td className="money-cell">{money(row.gross_sales_rwf)}</td><td>{money(row.listing_price)} <small>/ {money(row.wfp_benchmark_price)}</small></td><td><StatusPill value={row.verification_status ?? (row.deviation_flag === 'Y' ? 'FLAGGED' : 'PENDING')} /></td></tr>)}</tbody>
  </table>{!rows.length && <EmptyRows text={empty} />}</div>
}

function SalesTable({ rows }: { rows: HarvestSale[] }) {
  return <div className="table-scroll"><table><thead><tr><th>Date recorded</th><th>Harvest</th><th>Commodity</th><th>Quantity</th><th>Actual price / kg</th><th>Gross proceeds</th></tr></thead>
    <tbody>{rows.map((row) => <tr key={row.sale_id}><td>{day(row.sold_at)}</td><td>#{row.harvest_id}</td><td><strong>{row.commodity_name}</strong></td><td>{number(row.quantity_kg)} kg</td><td>{money(row.price_per_kg)}</td><td className="money-cell">{money(row.gross_amount_rwf)} RWF</td></tr>)}</tbody>
  </table>{!rows.length && <EmptyRows text="No sale receipts have been recorded yet." />}</div>
}

function LoanTable({ rows, empty }: { rows: Loan[]; empty: string }) {
  return <div className="table-scroll"><table><thead><tr><th>Loan</th><th>Farmer</th><th>Amount</th><th>Rate</th><th>Purpose / crop</th><th>Applied</th><th>Status</th></tr></thead>
    <tbody>{rows.map((row) => <tr key={row.loan_id}><td><strong>#{row.loan_id}</strong></td><td>{row.farmer_name ?? 'You'}</td><td className="money-cell">{money(row.amount)}</td><td>{number(row.interest_rate)}%</td><td>{row.loan_purpose || '—'}{row.target_commodity_name && <small className="cell-sub">{row.target_commodity_name}</small>}</td><td>{day(row.applied_at)}</td><td><StatusPill value={row.status ?? 'PENDING'} /></td></tr>)}</tbody>
  </table>{!rows.length && <EmptyRows text={empty} />}</div>
}

function LoanList({ rows, empty }: { rows: Loan[]; empty: string }) {
  return <div className="activity-list">{rows.slice(0, 5).map((row) => <div className="activity-item" key={row.loan_id}><div className="activity-icon loan-icon"><HandCoins size={16} /></div><div className="activity-copy"><strong>Loan #{row.loan_id}</strong><small>{money(row.amount)} · {day(row.applied_at)}</small></div><StatusPill value={row.status ?? 'PENDING'} /></div>)}{!rows.length && <EmptyRows text={empty} />}</div>
}

function MarketList({ rows }: { rows: MarketPrice[] }) {
  return <div className="market-list">{rows.map((row, index) => <div className="market-item" key={`${row.commodity_name}-${row.market_name}-${index}`}><div className="commodity-icon"><Leaf size={17} /></div><div className="market-copy"><strong>{row.commodity_name}</strong><small>{row.market_name} · {day(row.price_date)}</small></div><strong className="market-price">{money(row.price_rwf)}</strong></div>)}{!rows.length && <EmptyRows text="No local market prices found." />}</div>
}

function AuditList({ rows }: { rows: AdminDashboard['recent_audit'] }) {
  return <div className="activity-list">{rows.slice(0, 6).map((row) => <div className="activity-item" key={row.audit_id}><div className="activity-icon audit-icon"><Activity size={15} /></div><div className="activity-copy"><strong>{row.action} · {row.table_name}</strong><small>{row.changed_by} · {day(row.changed_at)}</small></div></div>)}{!rows.length && <EmptyRows text="No audit events have been recorded yet." />}</div>
}

function ObjectHealth({
  objects,
  errors,
  missing,
}: {
  objects: AdminDashboard['objects']
  errors: AdminDashboard['errors']
  missing: string[]
}) {
  const healthy = objects.filter((item) => item.status === 'VALID').length
  return <div className="health-wrap"><div className={`health-banner ${missing.length ? 'health-warning' : 'health-ok'}`}><div className="health-symbol">{missing.length ? <X size={19} /> : <Check size={19} />}</div><div><strong>{missing.length ? `${missing.length} expected objects need attention` : 'All expected AgriFin objects are valid'}</strong><span>{healthy} valid object(s) · {errors.length} compiler error(s)</span></div></div>
    <div className="object-grid">{objects.map((item) => <div className="object-status" key={`${item.object_type}-${item.object_name}`}><span className={`object-dot ${item.status === 'VALID' ? 'object-valid' : 'object-invalid'}`} /><div><strong>{item.object_name}</strong><small>{item.object_type}</small></div><span className={`pill ${item.status === 'VALID' ? 'pill-success' : 'pill-danger'}`}>{item.status}</span></div>)}</div>
    {missing.map((name) => <p className="form-warning" key={name}>Missing or invalid: {name}</p>)}
  </div>
}

function TrendChart({
  points,
  large = false,
  commodityName = 'maize',
}: {
  points: Analytics['monthly_prices']
  large?: boolean
  commodityName?: string
}) {
  const values = points.map((point) => Number(point.median_price_rwf ?? 0)).filter((value) => Number.isFinite(value))
  if (!values.length) return <EmptyRows text="No monthly historical data is available." />
  const min = Math.min(...values)
  const max = Math.max(...values)
  const width = 720
  const height = large ? 230 : 140
  const padding = 22
  const range = max - min || 1
  const meanIndex = (values.length - 1) / 2
  const meanPrice = values.reduce((sum, value) => sum + value, 0) / values.length
  const regressionSlope = values.reduce(
    (sum, value, index) => sum + (index - meanIndex) * (value - meanPrice),
    0,
  ) / Math.max(values.reduce((sum, _value, index) => sum + (index - meanIndex) ** 2, 0), 1)
  const coordinates = values.map((value, index) => {
    const x = padding + (index / Math.max(values.length - 1, 1)) * (width - padding * 2)
    const y = height - padding - ((value - min) / range) * (height - padding * 2)
    return `${x},${y}`
  }).join(' ')
  const labels = points.filter((_, index) => index % Math.max(Math.ceil(points.length / 6), 1) === 0 || index === points.length - 1)
  return <div className={`chart-wrap ${large ? 'chart-large' : ''}`}><div className="chart-topline"><span>RWF {money(min)} – {money(max)}</span><span>{points.length} monthly observations · trend {regressionSlope >= 0 ? '+' : ''}{money(regressionSlope)} RWF/month</span></div><svg viewBox={`0 0 ${width} ${height}`} role="img" aria-label={`Monthly median ${commodityName} price trend`}><defs><linearGradient id="chartFill" x1="0" x2="0" y1="0" y2="1"><stop offset="0%" stopColor="#2b8a59" stopOpacity=".22" /><stop offset="100%" stopColor="#2b8a59" stopOpacity="0" /></linearGradient></defs><polygon points={`${padding},${height - padding} ${coordinates} ${width - padding},${height - padding}`} fill="url(#chartFill)" /><polyline points={coordinates} fill="none" stroke="#278451" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" />{values.map((value, index) => { const x = padding + (index / Math.max(values.length - 1, 1)) * (width - padding * 2); const y = height - padding - ((value - min) / range) * (height - padding * 2); return <circle key={index} cx={x} cy={y} r={large ? 3 : 2.5} fill="#fff" stroke="#278451" strokeWidth="2" /> })}</svg><div className="chart-labels">{labels.map((point) => <span key={point.month_label}>{point.month_label}</span>)}</div></div>
}

function ProvinceBars({ points }: { points: Analytics['province_prices'] }) {
  const max = Math.max(...points.map((point) => Number(point.median_price_rwf ?? 0)), 1)
  if (!points.length) return <EmptyRows text="No provincial prices are available." />
  return <div className="province-bars">{points.slice(0, 8).map((point) => <div className="province-row" key={point.province_name}><div><span>{point.province_name}</span><strong>{money(point.median_price_rwf)}</strong></div><div className="bar-track"><span style={{ width: `${Math.max((Number(point.median_price_rwf ?? 0) / max) * 100, 4)}%` }} /></div></div>)}</div>
}

function DistrictPriceComparison({ points }: { points: Analytics['district_potato_comparison'] }) {
  const months = [...new Set(points.map((point) => point.month_label))].sort()
  const series = [
    { key: 'MUSANZE', label: 'Musanze', color: '#278451' },
    { key: 'HUYE', label: 'Huye', color: '#db8b32' },
  ].map((district) => ({
    ...district,
    points: points
      .filter((point) => point.district_name.toUpperCase() === district.key)
      .filter((point) => Number.isFinite(Number(point.median_price_rwf))),
  }))
  const values = series.flatMap((district) => district.points.map((point) => Number(point.median_price_rwf)))
  if (!months.length || !values.length) {
    return <EmptyRows text="No Irish potato observations are available for Musanze or Huye." />
  }

  const width = 720
  const height = 190
  const padding = 22
  const min = Math.min(...values)
  const max = Math.max(...values)
  const range = max - min || 1
  const monthIndex = new Map(months.map((month, index) => [month, index]))
  const coordinate = (month: string, value: Amount) => {
    const index = monthIndex.get(month) ?? 0
    const x = padding + (index / Math.max(months.length - 1, 1)) * (width - padding * 2)
    const y = height - padding - ((Number(value) - min) / range) * (height - padding * 2)
    return `${x},${y}`
  }
  const labels = months.filter((_, index) =>
    index % Math.max(Math.ceil(months.length / 6), 1) === 0 || index === months.length - 1,
  )

  return (
    <div className="chart-wrap">
      <div className="chart-topline">
        <span>RWF {money(min)} – {money(max)}</span>
        <span>{months.length} months · Irish potato retail</span>
      </div>
      <svg viewBox={`0 0 ${width} ${height}`} role="img" aria-label="Monthly Irish potato median price comparison for Musanze and Huye">
        {series.map((district) => (
          <g key={district.key}>
            <polyline
              points={district.points.map((point) => coordinate(point.month_label, point.median_price_rwf)).join(' ')}
              fill="none"
              stroke={district.color}
              strokeWidth="3"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
            {district.points.map((point) => {
              const [cx, cy] = coordinate(point.month_label, point.median_price_rwf).split(',')
              return (
                <circle key={`${district.key}-${point.month_label}`} cx={cx} cy={cy} r="3" fill="#fff" stroke={district.color} strokeWidth="2">
                  <title>{`${district.label} · ${point.month_label}: ${money(point.median_price_rwf)}`}</title>
                </circle>
              )
            })}
          </g>
        ))}
      </svg>
      <div className="chart-labels">{labels.map((month) => <span key={month}>{month}</span>)}</div>
      <div className="chart-footnote">
        {series.map((district) => (
          <span key={district.key}><i className="legend-dot" style={{ backgroundColor: district.color }} />{district.label}</span>
        ))}
      </div>
    </div>
  )
}

function JourneyStep({ number: stepNumber, title, text }: { number: string; title: string; text: string }) {
  return <div className="journey-step"><span>{stepNumber}</span><div><strong>{title}</strong><small>{text}</small></div></div>
}

function StatusPill({ value }: { value: string }) {
  const normalized = value.toUpperCase()
  const tone = ['APPROVED', 'DISBURSED', 'VERIFIED', 'ACTIVE'].includes(normalized)
    ? 'pill-success'
    : ['REJECTED', 'INACTIVE', 'FLAGGED'].includes(normalized)
      ? 'pill-danger'
      : 'pill-warning'
  return <span className={`pill ${tone}`}><i />{normalized.replaceAll('_', ' ')}</span>
}

function EmptyRows({ text }: { text: string }) {
  return <div className="empty-rows"><Database size={17} /><span>{text}</span></div>
}

function errorMessage(error: unknown): string {
  if (error instanceof ApiError) {
    const fieldMessages = error.fieldErrors
      ? Object.values(error.fieldErrors).flat().map((item) => item.message)
      : []
    return fieldMessages.length
      ? `${error.message} ${fieldMessages.join(' ')}`
      : error.message
  }
  return error instanceof Error ? error.message : 'Something went wrong. Please try again.'
}

function money(value: Amount): string {
  const amount = Number(value)
  if (value == null || value === '' || !Number.isFinite(amount)) return '—'
  return new Intl.NumberFormat('en-RW', {
    style: 'currency',
    currency: 'RWF',
    maximumFractionDigits: 0,
  }).format(amount)
}

function number(value: unknown): string {
  if (
    value !== null &&
    typeof value !== 'string' &&
    typeof value !== 'number'
  ) {
    return '—'
  }
  const parsed = Number(value)
  return value == null || value === '' || !Number.isFinite(parsed)
    ? '—'
    : new Intl.NumberFormat('en-RW', { maximumFractionDigits: 2 }).format(parsed)
}

function day(value: string | null | undefined): string {
  if (!value) return '—'
  const date = new Date(value)
  return Number.isNaN(date.getTime())
    ? value
    : new Intl.DateTimeFormat('en-GB', {
        day: '2-digit',
        month: 'short',
        year: 'numeric',
        timeZone: 'Africa/Kigali',
      }).format(date)
}

function initials(value: string): string {
  return value.split(/[\s._-]+/).filter(Boolean).slice(0, 2).map((part) => part[0].toUpperCase()).join('')
}

function primaryRole(roles: string[]): string {
  if (roles.includes('SYSTEM_ADMIN')) return 'System Admin'
  if (roles.includes('MARKET_OFFICER')) return 'Market Officer'
  if (roles.includes('FARMER')) return 'Farmer'
  return 'AgriFin user'
}

function humanRole(role: string): string {
  return role === 'SYSTEM_ADMIN'
    ? 'Admin'
    : role === 'MARKET_OFFICER'
      ? 'Officer'
      : role === 'FARMER'
        ? 'Farmer'
        : role
}

export default App
