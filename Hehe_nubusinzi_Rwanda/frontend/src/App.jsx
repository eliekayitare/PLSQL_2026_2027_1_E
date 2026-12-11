import { useEffect, useRef, useState } from "react";
import { Eye, EyeOff, LogIn, LoaderCircle, Moon, Play, Sun, X } from "lucide-react";
import DashboardLayout from "./DashboardLayout";
import loginWallpaper from "./assets/hehe-login-wallpaper.jpg";

const approvedLogo = "/branding/hehe-logo.png";

async function fetchWithTimeout(url, options = {}, timeoutMs = 10000) {
  const controller = new AbortController();
  const timer = window.setTimeout(() => controller.abort(), timeoutMs);
  try { return await fetch(url, { ...options, signal: controller.signal }); }
  finally { window.clearTimeout(timer); }
}

function csrfToken() { return document.cookie.split("; ").find((part) => part.startsWith("hehe_csrf="))?.split("=")[1] || ""; }

export function ThemeToggle({ theme, onToggle, compact = false }) {
  const dark = theme === "dark";
  return <button type="button" onClick={onToggle} className={`theme-toggle ${compact ? "theme-toggle-compact" : ""}`} aria-label={`Switch to ${dark ? "light" : "dark"} theme`} title={`Switch to ${dark ? "light" : "dark"} theme`}>{dark ? <Sun size={compact ? 17 : 18} /> : <Moon size={compact ? 17 : 18} />}{!compact && <span>{dark ? "Light" : "Dark"}</span>}</button>;
}

function VideoModal({ open, onClose }) {
  const videoRef = useRef(null);
  useEffect(() => { if (!open && videoRef.current) { videoRef.current.pause(); videoRef.current.currentTime = 0; } }, [open]);
  if (!open) return null;
  return <div className="video-modal-backdrop" role="dialog" aria-modal="true" aria-label="Discover HEHE N'UBUSINZI" onMouseDown={(event) => { if (event.target === event.currentTarget) onClose(); }}><div className="video-modal"><div className="video-modal-header"><div><p className="text-xs font-bold uppercase tracking-[.18em] text-teal-600">HEHE N&apos;UBUSINZI</p><h2 className="mt-1 text-lg font-bold">Discover HEHE N&apos;UBUSINZI</h2></div><button type="button" className="icon-button" onClick={onClose} aria-label="Close video"><X size={20} /></button></div><video ref={videoRef} className="video-modal-player" controls preload="metadata" poster="/branding/hehe-nubusinzi-wallpaper.jpg"><source src="/HEHE_NUBUSINZI_Final_Branded.mp4" type="video/mp4" />Your browser does not support the promotional video.</video></div></div>;
}

function LoginPage({ onLogin, theme, onToggleTheme }) {
  const [username, setUsername] = useState(""); const [password, setPassword] = useState(""); const [showPassword, setShowPassword] = useState(false); const [error, setError] = useState(""); const [loading, setLoading] = useState(false); const [videoOpen, setVideoOpen] = useState(false);
  async function submit(event) {
    event.preventDefault(); setError("");
    if (!username.trim() || !password) { setError("Enter your username and password."); return; }
    setLoading(true);
    try { const response = await fetchWithTimeout("/api/auth/login", { method: "POST", credentials: "include", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ username, password }) }, 30000); const body = await response.json(); if (!response.ok) throw new Error(body.error || "Sign-in was unsuccessful."); onLogin(body.user); }
    catch (requestError) { setError(requestError.name === "AbortError" ? "The sign-in request timed out. Try again." : requestError.message || "Unable to sign in. Try again."); }
    finally { setLoading(false); }
  }
  return <main className="login-shell"><section className="login-card"><div className="login-brand-panel"><img src={loginWallpaper} alt="Rwanda flag against a blue sky" className="login-wallpaper" /><div className="login-brand-overlay" /><div className="login-brand-content"><div className="login-logo-frame"><img src={approvedLogo} alt="HEHE N'UBUSINZI" className="login-logo" /></div><p className="login-slogan">Monitor. Understand. Respond.</p><h1>HEHE N&apos;UBUSINZI</h1><p className="login-system-title">Alcohol Consumption Monitoring and Early-Warning System in Rwanda.</p><p className="login-tagline">Evidence for a healthier Rwanda.</p><button type="button" className="video-teaser" onClick={() => setVideoOpen(true)}><span className="video-teaser-image"><img src="/branding/hehe-nubusinzi-wallpaper.jpg" alt="" /><span className="play-button"><Play size={20} fill="currentColor" /></span></span><span><strong>Discover HEHE N&apos;UBUSINZI</strong><small>Watch the introduction</small></span></button></div></div><div className="login-form-panel"><div className="login-topbar"><span className="login-kicker">Secure sign-in</span><ThemeToggle theme={theme} onToggle={onToggleTheme} compact /></div><h2>Welcome to HEHE N&apos;UBUSINZI</h2><p className="login-description">Access the monitoring workspace using your authorized application account.</p><form className="login-form" onSubmit={submit}><label htmlFor="username">Username<input id="username" name="username" autoComplete="username" value={username} onChange={(event) => setUsername(event.target.value)} /></label><label htmlFor="password">Password<div className="password-field"><input id="password" name="password" type={showPassword ? "text" : "password"} autoComplete="current-password" value={password} onChange={(event) => setPassword(event.target.value)} /><button type="button" className="password-toggle" aria-label={showPassword ? "Hide password" : "Show password"} onClick={() => setShowPassword((visible) => !visible)}>{showPassword ? <EyeOff size={18} /> : <Eye size={18} />}</button></div></label>{error && <p role="alert" className="form-error">{error}</p>}<button type="submit" disabled={loading} className="sign-in-button">{loading ? <LoaderCircle size={18} className="animate-spin" /> : <LogIn size={18} />} {loading ? "Signing in…" : "Sign in"}</button></form><p className="login-disclaimer">This system is for authorized monitoring users. It does not provide medical diagnosis or individualized advice.</p></div></section><VideoModal open={videoOpen} onClose={() => setVideoOpen(false)} /></main>;
}

function App() {
  const [theme, setTheme] = useState(() => window.localStorage.getItem("hehe-theme") || "light"); const [user, setUser] = useState(null); const [dashboardData, setDashboardData] = useState(null); const [checkingSession, setCheckingSession] = useState(true);
  useEffect(() => { document.documentElement.dataset.theme = theme; window.localStorage.setItem("hehe-theme", theme); }, [theme]);
  useEffect(() => { fetchWithTimeout("/api/dashboard", { credentials: "include" }, 10000).then(async (response) => (response.ok ? response.json() : null)).then((body) => { setUser(body?.user || null); setDashboardData(body || null); }).catch(() => { setUser(null); setDashboardData(null); }).finally(() => setCheckingSession(false)); }, []);
  const toggleTheme = () => setTheme((current) => current === "dark" ? "light" : "dark");
  async function logout() { try { await fetchWithTimeout("/api/auth/logout", { method: "POST", credentials: "include", headers: { "X-CSRF-Token": csrfToken() } }, 5000); } finally { setUser(null); setDashboardData(null); } }
  if (checkingSession) return <div className="session-loading"><LoaderCircle size={18} className="animate-spin" /> Checking your session…</div>;
  return user ? <DashboardLayout user={user} onLogout={logout} initialData={dashboardData} theme={theme} onToggleTheme={toggleTheme} /> : <LoginPage onLogin={(nextUser) => { setUser(nextUser); setDashboardData(null); }} theme={theme} onToggleTheme={toggleTheme} />;
}

export default App;
