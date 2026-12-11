import { useMemo } from "react";
import { RotateCcw } from "lucide-react";
import geography from "./assets/rwanda-districts.json";

const BINS = [
  { label: "0% to below 10%", color: "#2563EB", test: (value) => value < 10 },
  { label: "10% to below 20%", color: "#16A34A", test: (value) => value < 20 },
  { label: "20% to below 30%", color: "#EAB308", test: (value) => value < 30 },
  { label: "30% to below 50%", color: "#F97316", test: (value) => value < 50 },
  { label: "50% to below 70%", color: "#DC2626", test: (value) => value < 70 },
  { label: "70% to 100%", color: "#7C3AED", test: () => true },
];
const MISSING_COLOR = "#D1D5DB";
const label = { all: "All respondents", male: "Male", female: "Female" };
const normalize = (value) => String(value || "").trim().toLowerCase();

function coordinatePairs(geometry) {
  const rings = geometry?.type === "Polygon" ? geometry.coordinates : geometry?.coordinates?.flat() || [];
  return rings.flat().filter((point) => Array.isArray(point) && point.length >= 2);
}

function pathFor(geometry, project) {
  const polygons = geometry?.type === "Polygon" ? [geometry.coordinates] : geometry?.coordinates || [];
  return polygons.map((rings) => rings.map((ring) => ring.map((point, index) => `${index ? "L" : "M"}${project(point[0], point[1])}`).join(" ") + " Z").join(" ")).join(" ");
}

function colorFor(row) {
  const value = Number(row?.sample_percent);
  if (!Number.isFinite(value) || value < 0 || value > 100) return MISSING_COLOR;
  return BINS.find((bin) => bin.test(value))?.color || MISSING_COLOR;
}

export default function RwandaDistrictMap({ districtRows = [], genderRows = [], indicator = "all", selectedName = "", onSelect, onReset }) {
  const features = geography.features || [];
  const values = useMemo(() => {
    const result = new Map();
    if (indicator === "all") {
      districtRows.forEach((row) => result.set(normalize(row.district_name), row));
    } else {
      const genderKey = indicator === "male" ? "m" : "f";
      genderRows.filter((row) => {
        const code = normalize(row.gender);
        return (code === genderKey || code === indicator || (indicator === "male" && code === "man") || (indicator === "female" && code === "woman"));
      }).forEach((row) => result.set(normalize(row.district_name), row));
    }
    return result;
  }, [districtRows, genderRows, indicator]);
  const bounds = useMemo(() => { const points = features.flatMap((feature) => coordinatePairs(feature.geometry)); return { minX: Math.min(...points.map((p) => p[0])), maxX: Math.max(...points.map((p) => p[0])), minY: Math.min(...points.map((p) => p[1])), maxY: Math.max(...points.map((p) => p[1])) }; }, [features]);
  const project = (longitude, latitude) => { const width = 560; const height = 500; const pad = 20; const x = pad + ((longitude - bounds.minX) / (bounds.maxX - bounds.minX)) * (width - pad * 2); const y = height - pad - ((latitude - bounds.minY) / (bounds.maxY - bounds.minY)) * (height - pad * 2); return `${x.toFixed(1)},${y.toFixed(1)}`; };
  return <section className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm" aria-label="Interactive Rwanda district demographic map"><div className="flex flex-wrap items-start justify-between gap-3"><div><h2 className="font-bold text-[#0F172A]">Rwanda district demographic map</h2><p className="mt-1 text-xs text-slate-500">{label[indicator]} unweighted comparable sample percentage. Colors show percentage intervals, not clinical risk classifications.</p></div>{selectedName && <button type="button" onClick={onReset} className="flex items-center gap-1 rounded-lg border border-slate-300 px-3 py-2 text-xs font-semibold text-slate-700"><RotateCcw size={14} /> Reset district</button>}</div><div className="mt-4 flex flex-wrap items-center gap-3"><label className="text-xs font-semibold text-slate-600">Indicator<select value={indicator} onChange={(event) => onSelect("", event.target.value)} className="ml-2 rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs font-normal"><option value="all">All respondents</option><option value="male">Male</option><option value="female">Female</option></select></label><label className="text-xs font-semibold text-slate-600">Select district<select aria-label="Select a Rwanda district" value={selectedName} onChange={(event) => onSelect(event.target.value, indicator)} className="ml-2 max-w-[190px] rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs font-normal"><option value="">Choose a district</option>{features.map((feature) => <option key={feature.properties.shapeName} value={feature.properties.shapeName}>{feature.properties.shapeName}</option>)}</select></label></div><div className="mt-4 grid gap-5 lg:grid-cols-[1.25fr_.75fr] lg:items-center"><div className="min-w-0 overflow-hidden rounded-xl bg-slate-50 p-2"><svg viewBox="0 0 560 500" className="h-auto w-full" role="img" aria-label="Rwanda district choropleth map">{features.map((feature) => { const name = feature.properties.shapeName; const row = values.get(normalize(name)); const active = normalize(name) === normalize(selectedName); const value = Number(row?.sample_percent); const valueText = Number.isFinite(value) && value >= 0 && value <= 100 ? `${value.toFixed(2)}%` : "Data unavailable"; return <path key={name} d={pathFor(feature.geometry, project)} fill={colorFor(row)} stroke={active ? "#0F172A" : "#FFFFFF"} strokeWidth={active ? 3 : 1.2} vectorEffect="non-scaling-stroke" tabIndex="0" role="button" aria-label={`${name}: ${valueText}`} onClick={() => onSelect(name, indicator)} onKeyDown={(event) => { if (event.key === "Enter" || event.key === " ") { event.preventDefault(); onSelect(name, indicator); } }}><title>{`${name} · ${valueText}`}</title></path>; })}</svg></div><div className="space-y-4"><div className="rounded-xl border border-slate-200 bg-slate-50 p-4"><p className="text-xs font-bold uppercase tracking-wide text-slate-500">Legend</p><div className="mt-3 grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-2">{BINS.map((bin) => <div key={bin.label} className="flex items-center gap-2 text-[11px] text-slate-600"><span className="h-3 w-3 shrink-0 rounded-sm" style={{ backgroundColor: bin.color }} />{bin.label}</div>)}<div className="flex items-center gap-2 text-[11px] text-slate-600"><span className="h-3 w-3 shrink-0 rounded-sm" style={{ backgroundColor: MISSING_COLOR }} />Unavailable</div></div></div><p className="text-xs leading-5 text-slate-500">Boundaries are geographic only. Statistics are joined at runtime from authorized application APIs and are not embedded in the GeoJSON.</p></div></div></section>;
}
