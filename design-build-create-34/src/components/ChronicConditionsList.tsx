import React from "react";
import {
  Activity,        // generic vitals
  Heart,           // heart disease
  Droplet,         // diabetes (insulin/blood)
  Wind,            // asthma / COPD (breathing)
  Brain,           // depression
  Bone,            // arthritis
  Scale,           // obesity
  Gauge,           // hypertension (pressure)
  TestTube,        // cholesterol (lab)
  HelpCircle,
  Info,
  ArrowUp,
  ArrowDown,
  ArrowRight,
} from "lucide-react";

// Note: lucide-react doesn't have a "Kidney" icon. I'll use `Droplets` (plural)
// or `Filter` as a stand-in. Below uses Droplets for kidney disease.
import { Droplets, Filter } from "lucide-react";
import { useNavigate } from "react-router-dom";

// ─────────────────────────────────────────────────────────────────────────────
// Shared helpers
// ─────────────────────────────────────────────────────────────────────────────

const fmt = new Intl.NumberFormat("en-US");

// ─────────────────────────────────────────────────────────────────────────────
// Chronic Conditions data
// ─────────────────────────────────────────────────────────────────────────────

const chronicConditions = [
  { name: "Obesity", patients: 2029, pct: 21.0, icon: Scale, color: "text-amber-500" },
  { name: "Hypertension", patients: 1836, pct: 19.0, icon: Gauge, color: "text-rose-500" },
  { name: "Diabetes", patients: 1546, pct: 16.0, icon: Droplet, color: "text-blue-500" },
  { name: "High Cholesterol", patients: 1353, pct: 14.0, icon: TestTube, color: "text-orange-500" },
  { name: "Heart Disease", patients: 870, pct: 9.0, icon: Heart, color: "text-rose-600" },
  { name: "Arthritis", patients: 773, pct: 8.0, icon: Bone, color: "text-slate-500" },
  { name: "Depression", patients: 676, pct: 7.0, icon: Brain, color: "text-violet-500" },
  { name: "Asthma", patients: 580, pct: 6.0, icon: Wind, color: "text-cyan-500" },
  { name: "Chronic Kidney Disease", patients: 387, pct: 4.0, icon: Droplets, color: "text-teal-500" },
  { name: "COPD", patients: 290, pct: 3.0, icon: Wind, color: "text-indigo-500" },
];

interface ChronicConditionsListProps {
  /** Where the user clicked through from. Passed to the destination
   *  so it can render the correct "Back to ..." label. */
  from?: "executive-summary" | "journeys" | "active-patients" | "engage-users";
  numOffset?: number; // for pagination, if we wanted to expand beyond top 10
}

const TOTAL_PATIENTS = 56842;

// ─────────────────────────────────────────────────────────────────────────────
// Shared: card title with hover-explainer
// (supports an optional rightSlot used by the conditions list header)
// ─────────────────────────────────────────────────────────────────────────────


const CardTitleWithInfo: React.FC<{
  title: string;
  subtitle?: string;
  tooltip: string;
  rightSlot?: React.ReactNode;
}> = ({ title, subtitle, tooltip, rightSlot }) => (
  <div className="flex items-start justify-between gap-2">
    <div>
      <h3 className="text-base font-semibold text-slate-900 flex items-center gap-1.5">
        {title}
        <span className="group relative inline-flex">
          <HelpCircle
            size={13}
            className="text-slate-400 hover:text-slate-600 cursor-help"
          />
          <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 top-full mt-1.5 z-50 w-56 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
            {tooltip}
            <span className="absolute -top-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
          </span>
        </span>
      </h3>
      {subtitle && <p className="text-xs text-slate-500 mt-0.5">{subtitle}</p>}
    </div>
    {rightSlot}
  </div>
);

// ─────────────────────────────────────────────────────────────────────────────
// Component: Top Chronic Conditions list  (DEFAULT EXPORT — unchanged usage)
// ─────────────────────────────────────────────────────────────────────────────

const ChronicConditionsList: React.FC<ChronicConditionsListProps> = ({ from = "executive-summary", numOffset = 10 }) => {
  const maxPatients = Math.max(...chronicConditions.map((c) => c.patients));
  const navigate = useNavigate();
  const totalAffected = chronicConditions.reduce((sum, c) => sum + c.patients, 0);

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 flex flex-col">

      <CardTitleWithInfo
        title="Top Chronic Conditions"
        tooltip="Number of patients diagnosed with each chronic condition, ranked by prevalence. Percentages are of the total patient population. Hover a row for context."
        rightSlot={
          <div className="text-right shrink-0">
            <div className="text-lg font-bold text-slate-900 tabular-nums leading-none">
              {totalAffected.toLocaleString()}
            </div>
            <div className="text-[11px] text-slate-500 mt-1">Affected Patients</div>
          </div>
        }
      />

      {/* Column headers */}
      <div className="grid grid-cols-[1fr_90px_120px] gap-1 mt-3 pb-2 border-b border-slate-100 text-[13px] text-slate-500 font-medium">
        <span>Condition</span>
        <span className="text-right">Patients</span>
        <span className="text-right">% of Total</span>
      </div>

      {/* Rows */}
      <div className="divide-y divide-slate-50 flex-1">
        {chronicConditions.slice(0, numOffset).map((c) => {
          const Icon = c.icon;
          const widthPct = (c.patients / maxPatients) * 100;
          const isDiabetes = c.name === "Diabetes";
          return (
            <div
              key={c.name}
              className={`grid grid-cols-[1fr_90px_120px] gap-2 items-center py-2.5 group relative hover:bg-slate-50 rounded -mx-2 px-2 cursor-help ${isDiabetes ? "cursor-pointer" : ""}`}
              title={`${c.name}: ${c.patients.toLocaleString()} patients (${c.pct.toFixed(1)}% of total population).`}
              onClick={() => { if (isDiabetes) navigate("/diabetes-details", { state: { from } }) }}
            >
              {/* Condition name + icon */}
              <div className="flex items-center gap-2 min-w-0">
                <div className="h-7 w-7 rounded-md bg-slate-50 flex items-center justify-center shrink-0">
                  <Icon size={14} className={c.color} />
                </div>
                <span className="text-sm text-slate-700 truncate">{c.name}</span>
              </div>

              {/* Patient count */}
              <div className="flex items-center justify-end">
                <span className="text-sm font-semibold text-slate-800 tabular-nums">
                  {c.patients.toLocaleString()}
                </span>
              </div>

              {/* Bar + percentage */}
              <div className="flex items-center justify-end gap-2">
                <div className="flex-1 h-1.5 bg-slate-100 rounded-full overflow-hidden max-w-[60px]">
                  <div
                    className="h-full bg-green-400 rounded-full"
                    style={{ width: `${widthPct}%` }}
                  />
                </div>
                <span className="text-[11px] text-slate-600 tabular-nums w-10 text-right">
                  {c.pct.toFixed(1)}%
                </span>
              </div>
            </div>
          );
        })}
      </div>
      <button
        onClick={() => navigate("/chronic-conditions")}
        className="mt-4 pt-3 border-t border-slate-100 text-xs font-semibold text-violet-600 hover:text-violet-700 flex items-center gap-1.5 group/link transition-colors"
      >
        View Chronic Conditions Insights
        <ArrowRight size={12} className="transition-transform group-hover/link:translate-x-0.5" />
      </button>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// MULTIMORBIDITY PROFILE  (NAMED EXPORT)
// Donut + breakdown of how many chronic conditions each affected patient has.
// Import with:  import { MultimorbidityProfile } from "./ChronicConditionsList";
// ─────────────────────────────────────────────────────────────────────────────

interface MultimorbidityProfileProps {
  /** Total population the affected count is measured against. */
  totalPatients?: number;
}

interface Band {
  label: string;
  patients: number;
  color: string;     // solid hex for the donut + dot
  barClass: string;  // tailwind bg-* for the progress bar fill
}

// Affected patients split by how many chronic conditions they carry.
// (Affected total = 10,340 = 18.2% of the 56,842 population.)
const morbidityBands: Band[] = [
  { label: "1 Condition", patients: 5243, color: "#10b981", barClass: "bg-violet-400" },
  { label: "2 Conditions", patients: 2834, color: "#3b82f6", barClass: "bg-blue-500" },
  { label: "3 Conditions", patients: 1407, color: "#14b8a6", barClass: "bg-teal-500" },
  { label: "4+ Conditions", patients: 856, color: "#f59e0b", barClass: "bg-amber-500" },
];

// ─── Donut (hand-built SVG) ──────────────────────────────────────────────────

// ─── Donut (hand-built SVG) ──────────────────────────────────────────────────

const MorbidityDonut: React.FC<{
  bands: Band[];
  total: number;
  centerValue: string;
  centerLabel: string;
}> = ({ bands, total, centerValue, centerLabel }) => {
  const size = 220;
  const cx = size / 2;
  const cy = size / 2;
  const radius = 80;        // arc centre-line radius
  const stroke = 40;        // ring thickness
  const circumference = 2 * Math.PI * radius;
  const gapDeg = 2;
  const navigate = useNavigate();

  const [hovered, setHovered] = React.useState<number | null>(null);

  let cumulative = 0;

  // Pre-compute each segment's mid-angle so we can place a tooltip over it
  const segMeta = (() => {
    let acc = 0;
    return bands.map((b) => {
      const frac = b.patients / total;
      const midFrac = acc + frac / 2;
      acc += frac;
      const angle = midFrac * 2 * Math.PI - Math.PI / 2;
      return {
        frac,
        // tooltip anchor pulled slightly outside the ring
        tx: cx + (radius + stroke / 2) * Math.cos(angle),
        ty: cy + (radius + stroke / 2) * Math.sin(angle),
      };
    });
  })();

  return (
    <div className="relative w-full max-w-[220px]">
      <svg viewBox={`0 0 ${size} ${size}`} className="w-full h-auto">
        {/* Track */}
        <circle cx={cx} cy={cy} r={radius} fill="none" stroke="#f1f5f9" strokeWidth={stroke} />

        {/* Segments — rotate so the first starts at 12 o'clock */}
        <g transform={`rotate(-90 ${cx} ${cy})`}>
          {bands.map((b, i) => {
            const frac = b.patients / total;
            const segLen = frac * circumference;
            const gapLen = (gapDeg / 360) * circumference;
            const dash = Math.max(0, segLen - gapLen);
            const offset = -((cumulative / total) * circumference);
            cumulative += b.patients;
            const isHover = hovered === i;
            return (
              <circle
                key={b.label}
                cx={cx}
                cy={cy}
                r={radius}
                fill="none"
                stroke={b.color}
                strokeWidth={isHover ? stroke + 6 : stroke}
                strokeDasharray={`${dash} ${circumference - dash}`}
                strokeDashoffset={offset}
                strokeLinecap="butt"
                onMouseEnter={() => setHovered(i)}
                onMouseLeave={() => setHovered(null)}
                className="cursor-pointer transition-all duration-150"
                style={{ opacity: hovered === null || isHover ? 1 : 0.55 }}
              />
            );
          })}
        </g>

        {/* In-segment percentage labels */}
        {(() => {
          let acc = 0;
          return bands.map((b) => {
            const frac = b.patients / total;
            const midFrac = acc + frac / 2;
            acc += frac;
            const angle = midFrac * 2 * Math.PI - Math.PI / 2;
            const lx = cx + radius * Math.cos(angle);
            const ly = cy + radius * Math.sin(angle);
            return (
              <text
                key={b.label}
                x={lx}
                y={ly}
                textAnchor="middle"
                dominantBaseline="middle"
                fontSize="12"
                fontWeight="400"
                fill="#ffffff"
                pointerEvents="none"
              >
                {(frac * 100).toFixed(1)}%
              </text>
            );
          });
        })()}

        {/* Center label */}
        <text x={cx} y={cy - 6} textAnchor="middle" dominantBaseline="middle" fontSize="20" fontWeight="500" fill="#0f172a" pointerEvents="none">
          {centerValue}
        </text>
        <text x={cx} y={cy + 20} textAnchor="middle" dominantBaseline="middle" fontSize="13" fill="#64748b" pointerEvents="none">
          {centerLabel}
        </text>
      </svg>

      {/* Styled tooltip (matches HelpCircle hover style) */}
      {hovered !== null && (
        <div
          className="absolute z-50 -translate-x-1/2 -translate-y-full px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none whitespace-nowrap"
          style={{
            left: `${(segMeta[hovered].tx / size) * 100}%`,
            top: `${(segMeta[hovered].ty / size) * 100}%`,
            marginTop: -6,
          }}
        >
          <span className="font-semibold">{bands[hovered].label}</span>
          {": "}
          {fmt.format(bands[hovered].patients)} patients ({(segMeta[hovered].frac * 100).toFixed(1)}%)
          <span className="absolute -bottom-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
        </div>
      )}
    </div>
  );
};

export const MultimorbidityProfile: React.FC<MultimorbidityProfileProps> = ({
  totalPatients = TOTAL_PATIENTS,
}) => {
  const totalAffected = morbidityBands.reduce((sum, b) => sum + b.patients, 0);
  const affectedPct = ((totalAffected / totalPatients) * 100).toFixed(1);
  const maxPatients = Math.max(...morbidityBands.map((b) => b.patients));
  const navigate = useNavigate();

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-6 flex flex-col">
      {/* Header */}
      <div className="flex items-start justify-between gap-3 mb-6">
        <div>
          <h3 className="text-base font-semibold text-slate-900 flex items-center gap-1.5">
            Multimorbidity Profile
            <span className="group relative inline-flex">
              <HelpCircle size={16} className="text-slate-400 hover:text-slate-600 cursor-help" />
              <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 top-full mt-1.5 z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
                Distribution of affected patients by how many chronic conditions they carry. A patient counted here has one or more chronic diagnoses. Percentages are of the affected population, not the whole panel.
                <span className="absolute -top-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
              </span>
            </span>
          </h3>
          <p className="text-sm text-slate-500 mt-1">Number of chronic conditions per patient</p>
          <p className="text-sm text-slate-500">Based on patients with one or more chronic condition.</p>
        </div>
        <div className="text-right shrink-0">
          <div className="text-lg font-bold text-slate-900 tabular-nums leading-none">
            {fmt.format(totalAffected)}
          </div>
          <div className="text-[11px] text-slate-500 mt-1">Affected Patients</div>
          <div className="text-xs text-slate-400 mt-0.5">
            ({affectedPct}% of {fmt.format(totalPatients)} total patients)
          </div>
        </div>
      </div>

      {/* Body: donut + breakdown */}
      <div className="grid grid-cols-1 lg:grid-cols-[300px_1fr] gap-6 items-center">
        {/* Donut */}
        <div className="flex justify-center">
          <MorbidityDonut
            bands={morbidityBands}
            total={totalAffected}
            centerValue={fmt.format(totalAffected)}
            centerLabel="Affected Patients"
          />
        </div>

        {/* Breakdown table */}
        <div>
          {/* Column headers */}
          <div className="grid grid-cols-[3fr_1fr] gap-3 pb-3 border-b border-slate-100 text-xs font-semibold uppercase tracking-wide text-slate-500">
            <span>Chronic Conditions</span>
            <span className="text-right">Patients</span>
          </div>

          {/* Rows */}
          <div className="divide-y">
            {morbidityBands.map((b) => {
              const pct = (b.patients / totalAffected) * 100;
              return (
                <div
                  key={b.label}
                  className="grid grid-cols-[3fr_1fr] gap-3 items-center py-4 group hover:bg-slate-100 rounded -mx-2 px-2 transition-colors"
                >
                  {/* Label + dot */}
                  <div className="flex items-center gap-2.5 min-w-0">
                    <span
                      className="h-3 w-3 rounded-full shrink-0"
                      style={{ backgroundColor: b.color }}
                    />
                    <span className="text-sm font-medium text-slate-700 truncate">{b.label}</span>
                  </div>

                  {/* Patients */}
                  <div className="text-right text-base font-bold text-slate-900 tabular-nums">
                    {fmt.format(b.patients)}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </div>
      <button
        onClick={() => navigate("/chronic-conditions")}
        className="mt-auto pt-3 border-t border-slate-100 text-xs font-semibold text-violet-600 hover:text-violet-700 flex items-center gap-1.5 group/link transition-colors self-start w-fit"
      >
        View multimorbidity Report
        <ArrowRight size={12} className="transition-transform group-hover/link:translate-x-0.5" />
      </button>
    </div>
  );
};

export default ChronicConditionsList;
