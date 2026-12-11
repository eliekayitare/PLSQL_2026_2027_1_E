import { BarChart3, BellRing, BrainCircuit, Building2, LineChart, ShieldCheck, Users } from "lucide-react";
const soberLiving = "/branding/hehe-nubusinzi-wallpaper.jpg";
const healthyChoice = "/branding/healthy-choice.jpg";
const socialChoice = "/branding/social-choice.webp";
const visuals = { districts: soberLiving, demographics: healthyChoice, history: socialChoice, predictions: healthyChoice, alerts: socialChoice, assistant: soberLiving, administration: healthyChoice };
const icons = { districts: Building2, demographics: Users, history: LineChart, predictions: BarChart3, alerts: BellRing, assistant: BrainCircuit, administration: ShieldCheck };

export default function PageHeader({ section, title, description, eyebrow = "HEHE N'UBUSINZI" }) {
  const Icon = icons[section] || LineChart;
  return <section className="page-header" aria-labelledby={`${section}-page-title`}>
    <div className="relative z-10 max-w-3xl"><p className="page-eyebrow">{eyebrow}</p><h1 id={`${section}-page-title`} className="page-title">{title}</h1><p className="page-description">{description}</p></div>
    <div className="page-header-visual"><img src={visuals[section] || soberLiving} alt="" /><div className="page-header-overlay" /><Icon aria-hidden="true" size={32} /></div>
  </section>;
}
