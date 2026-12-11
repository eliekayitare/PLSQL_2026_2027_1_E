import { Component } from "react";
import { AlertTriangle } from "lucide-react";

export default class PageErrorBoundary extends Component {
  state = { hasError: false };
  static getDerivedStateFromError() { return { hasError: true }; }
  componentDidCatch(error) { console.error("Analytics page render error", error); }
  render() {
    if (!this.state.hasError) return this.props.children;
    return <section className="mx-auto max-w-2xl rounded-2xl border border-red-200 bg-red-50 p-6 text-red-800" role="alert"><div className="flex items-start gap-3"><AlertTriangle className="mt-0.5 shrink-0" size={20} /><div><h1 className="font-bold">This page could not be displayed</h1><p className="mt-2 text-sm leading-6">The approved statistics response was incomplete or the page encountered an unexpected rendering problem. Other navigation remains available.</p><button type="button" onClick={() => window.location.reload()} className="mt-4 rounded-lg bg-[#0F172A] px-4 py-2 text-sm font-semibold text-white">Reload page</button></div></div></section>;
  }
}
