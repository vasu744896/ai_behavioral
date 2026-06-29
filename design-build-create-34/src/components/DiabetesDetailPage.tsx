import React, { useState } from "react";
import {
  ArrowLeft,
  Filter,
  Info,
} from "lucide-react";
import { useLocation, useNavigate } from "react-router-dom";

// ─────────────────────────────────────────────────────────────────────────────
// SIZE TOKENS — Change these to scale the whole page consistently.
// Use any Tailwind text-* class or arbitrary [px] value.
// ─────────────────────────────────────────────────────────────────────────────

const SIZES = {
  // Section / card headings
  sectionTitle: "text-lg",        // "Journey Funnel", "Engagement Level Distribution"

  // Filters
  filterLabel: "text-sm",         // dropdown button text

  // Funnel
  funnelStageLabel: "text-sm",    // "Pre-Diagnosis", "Diagnosis", etc.
  funnelValue: "text-sm",         // "10,200 (100%)"

  // Legends & chart annotations
  legendText: "text-sm",          // "High Engagement", "Medium Engagement"
  axisTick: "11",                 // SVG fontSize for axis ticks (numeric string for SVG)
  axisLabel: "11",                // SVG fontSize for month labels

  // Donut legend
  donutLegendLabel: "text-sm",    // donut legend item label
  donutLegendValue: "text-base",  // "38%"

  // Friction points
  frictionLabel: "text-sm",       // friction point label on left
  frictionValue: "text-sm",       // "42%" inside the bar

  // Links / actions
  linkText: "text-sm",            // "View Full Journey →"
};

// ─────────────────────────────────────────────────────────────────────────────
// Data
// ─────────────────────────────────────────────────────────────────────────────

const journeyFunnel = [
  { stage: "Pre-Diagnosis",         value: 10335, pct: 100, color: "#10b981" }, // blue
  { stage: "Diagnosis",             value: 9095,  pct: 88,  color: "#2ac18a" }, // teal
  { stage: "Treatment Initiation",  value: 7185,  pct: 79,  color: "#1a8c62" }, // green
  { stage: "Monitoring",            value: 6457,  pct: 71,  color: "#0a5d3f" }, // amber
  { stage: "Controlled (A1c < 7%)", value: 5275,  pct: 56,  color: "#134834" }, // red
];

const a1cSeries = [
  { month: "May 2024", high: 9.2, medium: 8.1, low: 7.4 },
  { month: "Jun", high: 9.1, medium: 8.0, low: 7.3 },
  { month: "Jul", high: 9.0, medium: 7.9, low: 7.2 },
  { month: "Aug", high: 8.9, medium: 7.8, low: 7.2 },
  { month: "Sep", high: 8.8, medium: 7.7, low: 7.1 },
  { month: "Oct", high: 8.8, medium: 7.6, low: 7.0 },
  { month: "Nov", high: 8.7, medium: 7.5, low: 7.0 },
  { month: "Dec", high: 8.7, medium: 7.5, low: 6.9 },
  { month: "Jan 2025", high: 8.6, medium: 7.4, low: 6.9 },
  { month: "Feb", high: 8.6, medium: 7.4, low: 6.8 },
  { month: "Mar", high: 8.5, medium: 7.3, low: 6.8 },
  { month: "Apr", high: 8.5, medium: 7.3, low: 6.7 },
  { month: "May 2025", high: 8.4, medium: 7.2, low: 6.7 },
];

const engagementDonut = [
  { label: "Highly Engaged (8+ logins/Months)", value: 38, color: "#22c55e" },
  { label: "Moderately Engaged (4-7 logins/Months)", value: 33, color: "#3b82f6" },
  { label: "Low Engaged (1-3 logins/Months)", value: 22, color: "#f59e0b" },
  { label: "Not Engaged (0 logins/Months)", value: 7, color: "#94a3b8" },
];

const frictionPoints = [
  { label: "Delayed Diagnosis (>30 days)", value: 42, color: "#ef4444" },
  { label: "Lost to Follow-up (60+ days)", value: 35, color: "#f97316" },
  { label: "Treatment Non-adherence", value: 28, color: "#f59e0b" },
  { label: "Missed Lab Results (>3)", value: 23, color: "#a855f7" },
  { label: "Messages with 48h+ Response", value: 18, color: "#3b82f6" },
  { label: "No Follow-up Visit (90+ days)", value: 15, color: "#22c55e" },
];

type BackSource =
  | "executive-summary"
  | "dropoff"
  | "journeys"
  | "active-patients"
  | "engage-users";

interface BackTarget {
  path: string;
  label: string;
}

const backTargets: Record<BackSource, BackTarget> = {
  "executive-summary": { path: "/executive-summary", label: "Back to Executive Summary" },
  "dropoff":           { path: "/dropoff",           label: "Back to Drop-Off Analysis" },
  "journeys":   { path: "/journeys",   label: "Back to Patient Journey" },
  "active-patients":      { path: "/active-patients",      label: "Back to Active Users" },
  "engage-users":      { path: "/engage-users",      label: "Back to Engagement" },
};

const DEFAULT_BACK: BackTarget = backTargets["executive-summary"];


// ─────────────────────────────────────────────────────────────────────────────
// PATIENT JOURNEY PAGE
// ─────────────────────────────────────────────────────────────────────────────

const DiabetesDetailPage: React.FC = () => {

  const navigate = useNavigate();
  const location = useLocation();

  const from = (location.state as { from?: BackSource } | null)?.from;
  const backTarget = (from && backTargets[from]) || DEFAULT_BACK;

  return (
    <div className="bg-slate-50 p-6">
      {/* Page header */}
      <div className="flex items-center justify-between flex-wrap gap-3 mb-5">
        <div></div>
        <div className="flex items-center gap-2">
          <button
            onClick={() => navigate(backTarget.path)}
            className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700"
          >
            <ArrowLeft size={13} className="text-slate-500" />
             {backTarget.label}
          </button>
          <FilterDropdown label="Apr 1, 2025 – May 14, 2025" />
          <FilterDropdown label="Provider: Other" />
          <FilterDropdown label="Diabetes Type: All" />
          <FilterDropdown label="Smart Activity: All" />
        </div>
      </div>

      {/* Row 1: Journey Funnel + A1c Over Time */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 mb-5">
        {/* Journey Funnel */}
        <div className="bg-white rounded-xl border border-slate-200 p-5">
          <div className="flex items-center justify-between mb-4">
            <h3 className={`${SIZES.sectionTitle} font-semibold text-slate-900`}>
              Journey Funnel
            </h3>
            <button className={`${SIZES.linkText} text-blue-600 hover:text-blue-700 font-medium`}>
              View Full Journey →
            </button>
          </div>
          <JourneyFunnelChart data={journeyFunnel} />
        </div>

        {/* A1c Over Time by Engagement Level */}
        <div className="bg-white rounded-xl border border-slate-200 p-5">
          <div className="flex items-center justify-between mb-3">
            <h3 className={`${SIZES.sectionTitle} font-semibold text-slate-900`}>
              A1c Over Time by Engagement Level (Monthly)
            </h3>
          </div>
          <div className={`flex items-center gap-4 ${SIZES.legendText} text-slate-600 mb-2`}>
            <span className="flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-full bg-blue-500" /> High Engagement
            </span>
            <span className="flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-full bg-emerald-500" /> Medium Engagement
            </span>
            <span className="flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-full bg-amber-500" /> Low Engagement
            </span>
          </div>
          <A1cLineChart />
        </div>
      </div>

      {/* Row 2: Engagement Distribution Donut + Top Friction Points */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        {/* Engagement Distribution */}
        <div className="bg-white rounded-xl border border-slate-200 p-5">
          <h3 className={`${SIZES.sectionTitle} font-semibold text-slate-900 mb-4`}>
            Engagement Level Distribution
          </h3>
          <div className="flex items-center gap-6">
            <EngagementDonutChart data={engagementDonut} />
            <div className="flex-1 space-y-3">
              {engagementDonut.map((d) => (
                <div key={d.label} className="flex items-start gap-2.5">
                  <span
                    className="h-3 w-3 rounded-sm mt-1 shrink-0"
                    style={{ backgroundColor: d.color }}
                  />
                  <div className="flex-1 min-w-0">
                    <div className={`${SIZES.donutLegendLabel} text-slate-700`}>{d.label}</div>
                    <div className={`${SIZES.donutLegendValue} font-semibold text-slate-900 tabular-nums`}>
                      {d.value}%
                    </div>
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>

        {/* Top Friction Points */}
        <div className="bg-white rounded-xl border border-slate-200 p-5">
          <h3 className={`${SIZES.sectionTitle} font-semibold text-slate-900 mb-4`}>
            Top Friction Points
          </h3>
          <div className="space-y-3">
            {frictionPoints.map((f) => {
              const maxV = Math.max(...frictionPoints.map((x) => x.value));
              const widthPct = (f.value / maxV) * 100;
              return (
                <div key={f.label} className="flex items-center gap-3">
                  <div className={`${SIZES.frictionLabel} text-slate-700 w-[220px] shrink-0`}>
                    {f.label}
                  </div>
                  <div className="flex-1 h-7 bg-slate-50 rounded relative">
                    <div
                      className="h-full rounded"
                      style={{
                        width: `${widthPct}%`,
                        backgroundColor: f.color,
                      }}
                    />
                    <span className={`absolute right-2 top-1/2 -translate-y-1/2 ${SIZES.frictionValue} font-semibold text-slate-700`}>
                      {f.value}%
                    </span>
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Sub-components
// ─────────────────────────────────────────────────────────────────────────────

const FilterDropdown: React.FC<{ label: string }> = ({ label }) => (
  <button
    className={`flex items-center gap-1.5 px-3 py-2 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 ${SIZES.filterLabel} text-slate-700`}
  >
    {label}
    <svg className="w-3.5 h-3.5 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 9l-7 7-7-7" />
    </svg>
  </button>
);

// ─────────────────────────────────────────────────────────────────────────────
// Journey Funnel Chart — tapered trapezoid stages with color gradient
// ─────────────────────────────────────────────────────────────────────────────

const JourneyFunnelChart: React.FC<{ data: typeof journeyFunnel }> = ({ data }) => {
  const W = 320;
  const stageH = 52;          // slightly taller stages for the bigger fonts
  const gap = 4;
  const H = data.length * stageH + (data.length - 1) * gap;
  const cx = W / 2;
  const maxW = W * 0.95;
  const minW = W * 0.35;
  const [hoveredStage, setHoveredStage] = useState<number | null>(null);


  const widthAt = (i: number) => {
    const frac = data.length === 1 ? 0 : i / (data.length - 1);
    return maxW - (maxW - minW) * frac;
  };

  return (
    <div className="grid grid-cols-[160px_1fr_160px] gap-3 items-center">
      {/* Left column — stage labels */}
      <div className="flex flex-col gap-1">
        {data.map((s) => (
          <div
            key={`label-${s.stage}`}
            className={`${SIZES.funnelStageLabel} text-slate-700 text-right`}
            style={{ height: stageH, lineHeight: `${stageH}px` }}
          >
            {s.stage}
          </div>
        ))}
      </div>

      {/* Center column — funnel SVG */}
      <div className="flex justify-center">
        <svg
          viewBox={`0 0 ${W} ${H}`}
          width="100%"
          style={{ maxWidth: W }}
          className="h-auto"
        >
          {data.map((s, i) => {
            const topW = widthAt(i);
            const botW = widthAt(i + 1 < data.length ? i + 1 : i) * 0.96;
            const yTop = i * (stageH + gap);
            const yBot = yTop + stageH;
            const finalBotW = i === data.length - 1 ? topW * 0.7 : botW;
            const baseOpacity = 0.95 - i * 0.13;
            const isHovered = hoveredStage === i;

            return (
              <polygon
                key={s.stage}
                points={`
                  ${cx - topW / 2},${yTop}
                  ${cx + topW / 2},${yTop}
                  ${cx + finalBotW / 2},${yBot}
                  ${cx - finalBotW / 2},${yBot}
                `}
                fill={s.color}
                opacity={isHovered ? 1 : baseOpacity}
                style={{ transition: "opacity 0.15s" }}

              />
            );
          })}
        </svg>
      </div>

      {/* Right column — values */}
      <div className="flex flex-col gap-1">
        {data.map((s) => (
          <div
            key={`value-${s.stage}`}
            className={`${SIZES.funnelValue} font-semibold text-slate-800 tabular-nums`}
            style={{ height: stageH, lineHeight: `${stageH}px` }}
          >
            {s.value.toLocaleString()} ({s.pct}%)
          </div>
        ))}
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// A1c Over Time Line Chart
// ─────────────────────────────────────────────────────────────────────────────

const A1cLineChart: React.FC = () => {
  const W = 520;
  const H = 220;              // slightly taller for legibility
  const pad = { l: 34, r: 12, t: 12, b: 32 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;
  const yMin = 6;
  const yMax = 10;

  const xs = (i: number) => pad.l + (i / (a1cSeries.length - 1)) * innerW;
  const ys = (v: number) => pad.t + innerH - ((v - yMin) / (yMax - yMin)) * innerH;

  const buildPath = (key: "high" | "medium" | "low") =>
    a1cSeries.map((s, i) => `${i === 0 ? "M" : "L"} ${xs(i)} ${ys(s[key])}`).join(" ");

  const yTicks = [6, 7, 8, 9, 10];

  return (
    <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-auto">
      {yTicks.map((v) => (
        <g key={v}>
          <line x1={pad.l} x2={W - pad.r} y1={ys(v)} y2={ys(v)} stroke="#f1f5f9" />
          <text
            x={pad.l - 6}
            y={ys(v) + 4}
            textAnchor="end"
            fontSize={SIZES.axisTick}
            fill="#94a3b8"
          >
            {v}
          </text>
        </g>
      ))}
      <path d={buildPath("high")} fill="none" stroke="#3b82f6" strokeWidth="2.5" />
      <path d={buildPath("medium")} fill="none" stroke="#22c55e" strokeWidth="2.5" />
      <path d={buildPath("low")} fill="none" stroke="#f59e0b" strokeWidth="2.5" />
      {a1cSeries.map((s, i) => (
        <g key={s.month}>
          <circle cx={xs(i)} cy={ys(s.high)} r="3" fill="#3b82f6" />
          <circle cx={xs(i)} cy={ys(s.medium)} r="3" fill="#22c55e" />
          <circle cx={xs(i)} cy={ys(s.low)} r="3" fill="#f59e0b" />
          {i % 2 === 0 && (
            <text
              x={xs(i)}
              y={H - 12}
              textAnchor="middle"
              fontSize={SIZES.axisLabel}
              fill="#94a3b8"
            >
              {s.month.replace(" 2024", "").replace(" 2025", "")}
            </text>
          )}
        </g>
      ))}
    </svg>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Engagement Distribution Donut
// ─────────────────────────────────────────────────────────────────────────────

const EngagementDonutChart: React.FC<{ data: typeof engagementDonut }> = ({ data }) => {
  const C = 2 * Math.PI * 60;
  let offset = 0;

  return (
    <div className="relative aspect-square w-52 shrink-0">
      <svg viewBox="0 0 160 160" className="h-full w-full -rotate-90">
        {data.map((d) => {
          const len = (d.value / 100) * C;
          const seg = (
            <circle
              key={d.label}
              cx="80"
              cy="80"
              r="60"
              fill="none"
              stroke={d.color}
              strokeWidth="22"
              strokeDasharray={`${len} ${C - len}`}
              strokeDashoffset={-offset}
            />
          );
          offset += len;
          return seg;
        })}
      </svg>
    </div>
  );
};

export default DiabetesDetailPage;