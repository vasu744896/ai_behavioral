import React, { useMemo, useState } from "react";
import { useNavigate } from "react-router-dom";
import {
  ChevronRight,
  Download,
  HelpCircle,
  Info,
  Users as UsersIcon,
  Activity,
  ChevronDown,
  ArrowLeft,
  TrendingUp,
  TrendingDown,
  Sparkles,
  MapPin,
} from "lucide-react";

interface Props {
  dateRange?: { from: Date; to: Date };
}

// ─────────────────────────────────────────────────────────────────────────────
// Types & shared colors
// ─────────────────────────────────────────────────────────────────────────────

type ClusterTheme = { bg: string; text: string; dot: string; letter: string };

const clusterThemes: Record<string, ClusterTheme> = {
  "Cluster A": { bg: "bg-purple-100", text: "text-purple-700", dot: "bg-purple-500", letter: "A" },
  "Cluster B": { bg: "bg-emerald-100", text: "text-emerald-700", dot: "bg-emerald-500", letter: "B" },
  "Cluster C": { bg: "bg-amber-100", text: "text-amber-700", dot: "bg-amber-500", letter: "C" },
  "Cluster D": { bg: "bg-blue-100", text: "text-blue-700", dot: "bg-blue-500", letter: "D" },
  "Cluster E": { bg: "bg-rose-100", text: "text-rose-700", dot: "bg-rose-500", letter: "E" },
  "Cluster F": { bg: "bg-orange-100", text: "text-orange-700", dot: "bg-orange-500", letter: "F" },
};

// ─────────────────────────────────────────────────────────────────────────────
// Mock data
// ─────────────────────────────────────────────────────────────────────────────

const headlineCards = [
  { label: "Active Patients", value: "56,842", sub: "78.1% of registered", valueColor: "text-slate-900" },
  { label: "Avg. Sessions / Patient", value: "4.8", sub: "vs 3.2 prior period", valueColor: "text-slate-900" },
  { label: "Highly Engaged (≥ 0.70)", value: "12,408", sub: "21.8% of active", valueColor: "text-emerald-600" },
  { label: "Segments Represented", value: "6", sub: "of 8 patient segments", valueColor: "text-slate-900" },
  { label: "Avg. Session Duration", value: "5m 12s", sub: "vs 4m 28s prior", valueColor: "text-slate-900" },
];

// Engagement score distribution: 10 buckets from 0.0 to 1.0
const engagementHistogram = [
  { bucket: "0.0", pct: 3, count: 1705 },
  { bucket: "0.1", pct: 6, count: 3411 },
  { bucket: "0.2", pct: 9, count: 5116 },
  { bucket: "0.3", pct: 11, count: 6253 },
  { bucket: "0.4", pct: 13, count: 7390 },
  { bucket: "0.5", pct: 15, count: 8526 },
  { bucket: "0.6", pct: 13, count: 7390 },
  { bucket: "0.7", pct: 12, count: 6821 }, // threshold starts here
  { bucket: "0.8", pct: 10, count: 5684 },
  { bucket: "0.9", pct: 8, count: 4547 },
];
const ENGAGEMENT_THRESHOLD_INDEX = 7; // 0.70 bucket

const clusterTable = [
  { cluster: "Cluster A", sub: "Chronic Care", users: 18742, pct: 25.6, avgScore: 0.82, engagedRate: 68.7, scoreColor: "text-emerald-600", engagedColor: "text-emerald-600" },
  { cluster: "Cluster B", sub: "Medication Adherents", users: 16901, pct: 23.1, avgScore: 0.74, engagedRate: 54.2, scoreColor: "text-emerald-600", engagedColor: "text-emerald-600" },
  { cluster: "Cluster C", sub: "Wellness Trackers", users: 14532, pct: 19.8, avgScore: 0.61, engagedRate: 37.1, scoreColor: "text-blue-600", engagedColor: "text-blue-600" },
  { cluster: "Cluster D", sub: "Virtual Visit Users", users: 11843, pct: 16.2, avgScore: 0.58, engagedRate: 32.3, scoreColor: "text-blue-600", engagedColor: "text-blue-600" },
  { cluster: "Cluster E", sub: "Preventive Care", users: 6210, pct: 8.5, avgScore: 0.45, engagedRate: 21.8, scoreColor: "text-amber-600", engagedColor: "text-amber-600" },
  { cluster: "Cluster F", sub: "New Patients", users: 4211, pct: 5.7, avgScore: 0.38, engagedRate: 16.4, scoreColor: "text-amber-600", engagedColor: "text-amber-600" },
];

// SHAP-style engagement drivers: positive = increases engagement, negative = decreases
const engagementDrivers = [
  { label: "Booked appointment in first week", impact: 0.46, dir: "up" },
  { label: "Viewed lab results 3+ times", impact: 0.38, dir: "up" },
  { label: "Enabled push notifications", impact: 0.29, dir: "up" },
  { label: "Completed health profile", impact: 0.22, dir: "up" },
  { label: "Sent secure message to provider", impact: 0.18, dir: "up" },
  { label: "Long gap between sessions (>14d)", impact: 0.24, dir: "down" },
  { label: "Only 1 feature explored", impact: 0.19, dir: "down" },
];

// Engagement trend over time
const engagementTrend = [
  { date: "Apr 1", value: 0.62 },
  { date: "Apr 15", value: 0.64 },
  { date: "Apr 30", value: 0.66 },
  { date: "May 15", value: 0.68 },
  { date: "May 31", value: 0.69 },
  { date: "Jun 15", value: 0.71 },
  { date: "Jun 30", value: 0.73 },
];

// Top most engaged patients
const topPatients = [
  { id: "MRN-1029381", name: "Mohammed Al-Saud", cluster: "Cluster A", score: 0.96, lastVisit: "May 11, 2026" },
  { id: "MRN-1045562", name: "Fatimah Al-Qahtani", cluster: "Cluster C", score: 0.94, lastVisit: "May 10, 2026" },
  { id: "MRN-1057712", name: "Abdullah Al-Harbi", cluster: "Cluster B", score: 0.93, lastVisit: "May 11, 2026" },
  { id: "MRN-1072210", name: "Sarah Al-Otaibi", cluster: "Cluster D", score: 0.91, lastVisit: "May 9, 2026" },
  { id: "MRN-1077123", name: "Faisal Al-Anazi", cluster: "Cluster A", score: 0.89, lastVisit: "May 11, 2026" },
  { id: "MRN-1088871", name: "Aisha Al-Zahrani", cluster: "Cluster E", score: 0.86, lastVisit: "May 10, 2026" },
  { id: "MRN-1012234", name: "Omar Al-Mutairi", cluster: "Cluster B", score: 0.84, lastVisit: "May 9, 2026" },
  { id: "MRN-1099887", name: "Hessa Al-Rashid", cluster: "Cluster B", score: 0.82, lastVisit: "May 10, 2026" },
  { id: "MRN-1090021", name: "Noura Al-Subaie", cluster: "Cluster F", score: 0.81, lastVisit: "May 7, 2026" },
  { id: "MRN-1008812", name: "Yousef Al-Dossari", cluster: "Cluster C", score: 0.79, lastVisit: "May 6, 2026" },
];

const retentionProgrammes = [
  { band: "Highly Engaged (≥ 0.80)", bandDot: "bg-emerald-500", users: 8642, pct: 15.2, programme: "Loyalty Rewards", programmeColor: "bg-emerald-100 text-emerald-700", impact: "Retain", impactColor: "text-emerald-600" },
  { band: "Engaged (0.60 – 0.80)", bandDot: "bg-blue-500", users: 18931, pct: 33.3, programme: "Feature Discovery", programmeColor: "bg-blue-100 text-blue-700", impact: "Grow", impactColor: "text-blue-600" },
  { band: "Moderately Engaged (0.40 – 0.60)", bandDot: "bg-amber-500", users: 17204, pct: 30.3, programme: "Targeted Reminders", programmeColor: "bg-amber-100 text-amber-700", impact: "Activate", impactColor: "text-amber-600" },
  { band: "Low Engagement (< 0.40)", bandDot: "bg-rose-500", users: 12065, pct: 21.2, programme: "Win-Back Campaign", programmeColor: "bg-rose-100 text-rose-700", impact: "Recover", impactColor: "text-rose-600" },
];

// KSA region engagement breakdown
const regionBreakdown = [
  { region: "Central", city: "Riyadh, Qassim", patients: 22451, pct: 39.5, avgEngagement: 0.74, color: "bg-blue-500" },
  { region: "Western", city: "Jeddah, Madinah, Taif", patients: 19650, pct: 29.7, avgEngagement: 0.69, color: "bg-emerald-500" },
  { region: "Eastern", city: "Dammam, Al Khobar, Al Ahsa", patients: 14741, pct: 18.0, avgEngagement: 0.71, color: "bg-amber-500" }
];

// ─────────────────────────────────────────────────────────────────────────────

const EngageUsersPage: React.FC<Props> = () => {
  const navigate = useNavigate();

  return (
    <div className="space-y-5">
      {/* ── Header / Breadcrumb ───────────────────────────────────────── */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <nav className="text-xs text-slate-500 flex items-center gap-1.5">
          <span>Executive Summary</span>
          <ChevronRight size={12} className="text-slate-400" />
          <span className="text-slate-700">Active Patients</span>
        </nav>
        <div className="flex items-center gap-2">
          <button
            onClick={() => navigate("/executive-summary")}
            className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700"
          >
            <ArrowLeft size={13} className="text-slate-500" />
            Back to Executive Summary
          </button>
          <button className="h-8 w-8 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 flex items-center justify-center">
            <HelpCircle size={14} className="text-slate-500" />
          </button>
          <button className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700">
            <Download size={13} className="text-slate-500" />
            Export
          </button>
        </div>
      </div>

      {/* ── Banner ────────────────────────────────────────────────────── */}
      <div className="bg-emerald-50/40 border border-emerald-200/60 rounded-xl p-4">
        <div className="flex items-center gap-4 flex-wrap">
          <div className="flex items-center gap-3 flex-1 min-w-[280px]">
            <div className="h-11 w-11 rounded-full bg-emerald-100 flex items-center justify-center shrink-0">
              <UsersIcon size={18} className="text-emerald-600" />
            </div>
            <div>
              <div className="text-sm font-semibold text-slate-900">
                You are viewing Active Patients
              </div>
              <div className="text-xs text-slate-600 mt-0.5">
                Patients with at least one session in the selected date range — engagement insights below.
              </div>
            </div>
          </div>
          <div className="h-10 w-px bg-emerald-200 hidden md:block" />
          <div className="flex items-center gap-3 shrink-0">
            <div className="h-11 w-11 rounded-full bg-emerald-100 flex items-center justify-center">
              <Activity size={18} className="text-emerald-600" />
            </div>
            <div>
              <div className="text-[11px] text-slate-500">Entered from</div>
              <div className="text-sm font-semibold text-slate-900">
                Active Patients (Executive Summary)
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* ── Headline cards ────────────────────────────────────────────── */}
      <div className="grid grid-cols-2 lg:grid-cols-5 gap-3">
        {headlineCards.map((c) => (
          <div key={c.label} className="bg-white rounded-xl border border-slate-200 p-4">
            <div className="text-[11px] text-slate-500">{c.label}</div>
            <div className={`text-2xl font-bold mt-1 tabular-nums ${c.valueColor}`}>
              {c.value}
            </div>
            <div className="text-[11px] text-slate-500 mt-1">{c.sub}</div>
          </div>
        ))}
      </div>

      {/* ── Main grid: chart panels (left) + right rail ───────────────── */}
      <div className="grid grid-cols-1 xl:grid-cols-[1fr_420px] gap-5 items-start">
        {/* LEFT — multiple chart panels */}
        <div className="space-y-5">
          {/* Row 1: Engagement Distribution + Cluster table */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            <EngagementDistribution />
            <EngagementByCluster />
          </div>

          {/* Row 2: SHAP drivers + AUC-like trend */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            <EngagementDrivers />
            <EngagementTrend />
          </div>

          {/* Row 3: KSA region breakdown (full width) */}
          {/* <RegionBreakdown /> */}
        </div>

        {/* RIGHT rail */}
        <div className="space-y-4 xl:sticky xl:top-4">
          {/* <TopEngagedPatients onView={(id) => navigate(`/patient-details?id=${id}`)} /> */}
          <RegionBreakdown />
          <RetentionProgrammes />
        </div>
      </div>

      {/* Footer note */}
      <div className="bg-slate-50 border border-slate-200 rounded-xl px-4 py-3 flex items-center justify-between flex-wrap gap-2 text-[11px] text-slate-600">
        <div className="flex items-center gap-2">
          <Info size={12} className="text-slate-400" />
          Engagement scores are computed from session frequency, feature breadth, and recency. Higher scores indicate more active patients.
        </div>
        <div className="flex items-center gap-4">
          <span>Model: Engagement Score v1.4</span>
          <span>Last sync: 12 May 2026, 18:07 AST</span>
          <button className="text-emerald-600 hover:text-emerald-700 font-medium flex items-center gap-1">
            View methodology <ChevronRight size={12} />
          </button>
        </div>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// 1. Engagement Score Distribution (histogram with threshold line)
// ─────────────────────────────────────────────────────────────────────────────

const EngagementDistribution: React.FC = () => {
  const maxPct = Math.max(...engagementHistogram.map((b) => b.pct));
  // Bars go from rose (low) to emerald (high) — left-to-right gradient
  const barColors = [
    "#f43f5e", "#fb7185", "#fb923c", "#fbbf24", "#facc15",
    "#a3e635", "#84cc16", "#22c55e", "#10b981", "#059669",
  ];

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <div className="flex items-start justify-between gap-3 mb-4">
        <div>
          <h3 className="text-sm font-semibold text-slate-900">1. Engagement Score Distribution</h3>
          <p className="text-[11px] text-slate-500 mt-0.5">Distribution of engagement scores across all active patients</p>
        </div>
        <div className="text-right shrink-0">
          <div className="text-[11px] text-slate-500">Patients ≥ 0.70</div>
          <div className="text-xl font-bold text-emerald-600 tabular-nums">12,408</div>
          <div className="text-[10px] text-slate-500">21.8% of active</div>
        </div>
      </div>

      <div className="relative h-[200px] flex items-end gap-1.5 pl-6 pr-2">
        {/* Y axis ticks */}
        <div className="absolute left-0 inset-y-0 flex flex-col justify-between text-[9px] text-slate-400 pr-1">
          <span>20%</span>
          <span>15%</span>
          <span>10%</span>
          <span>5%</span>
          <span>0%</span>
        </div>
        {/* Grid lines */}
        {[0, 1, 2, 3].map((i) => (
          <div
            key={i}
            className="absolute left-6 right-2 border-t border-slate-100"
            style={{ top: `${(i / 4) * 100}%` }}
          />
        ))}

        {/* Bars */}
        {engagementHistogram.map((b, i) => {
          const heightPct = (b.pct / 20) * 100; // y-axis maxes at 20%
          return (
            <div key={b.bucket} className="flex-1 flex flex-col items-center justify-end h-full relative z-10">
              <div className="text-[9px] text-slate-600 font-medium mb-1 tabular-nums">{b.pct}%</div>
              <div
                className="w-full rounded-t-md transition-all hover:opacity-80"
                style={{
                  height: `${heightPct}%`,
                  backgroundColor: barColors[i],
                }}
                title={`${b.bucket}-${(parseFloat(b.bucket) + 0.1).toFixed(1)}: ${b.count.toLocaleString()} patients (${b.pct}%)`}
              />
            </div>
          );
        })}

        {/* Threshold dashed line at 0.70 */}
        <div
          className="absolute top-0 bottom-6 border-l-2 border-dashed border-emerald-500"
          style={{
            left: `calc(${(ENGAGEMENT_THRESHOLD_INDEX / 10) * 100}% + 1.5rem)`,
          }}
        >
          <div className="absolute -top-1 -translate-x-1/2 left-0 bg-emerald-50 border border-emerald-200 text-emerald-700 text-[10px] font-semibold px-2 py-0.5 rounded whitespace-nowrap">
            Highly Engaged ≥ 0.70
          </div>
        </div>
      </div>

      {/* X axis labels */}
      <div className="flex gap-1.5 pl-6 pr-2 mt-1.5">
        {engagementHistogram.map((b) => (
          <div key={b.bucket} className="flex-1 text-center text-[10px] text-slate-500 tabular-nums">
            {b.bucket}
          </div>
        ))}
      </div>
      <div className="text-center text-[11px] text-slate-500 mt-1">Engagement Score</div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// 2. Engagement by Cluster table
// ─────────────────────────────────────────────────────────────────────────────

const EngagementByCluster: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-5">
    <h3 className="text-sm font-semibold text-slate-900">2. Engagement by Cluster</h3>
    <p className="text-[11px] text-slate-500 mt-0.5">Average engagement score and engaged rate by behavioural cluster</p>

    <div className="mt-4 overflow-x-auto">
      <table className="w-full text-xs">
        <thead>
          <tr className="text-[10px] text-slate-500 font-medium border-b border-slate-100">
            <th className="text-left pb-2 pr-2">Cluster</th>
            <th className="text-right pb-2 px-2">Patients</th>
            <th className="text-right pb-2 px-2">%</th>
            <th className="text-right pb-2 px-2">Avg. Score</th>
            <th className="text-right pb-2 pl-2">Engaged %</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {clusterTable.map((c) => {
            const theme = clusterThemes[c.cluster];
            return (
              <tr key={c.cluster} className="hover:bg-slate-50/60">
                <td className="py-2.5 pr-2">
                  <div className="flex items-center gap-2">
                    <span className={`h-6 w-6 rounded-full ${theme.bg} ${theme.text} flex items-center justify-center text-[10px] font-bold`}>
                      {theme.letter}
                    </span>
                    <div className="flex flex-col">
                      <span className="text-[11px] font-semibold text-slate-800">{c.cluster}</span>
                      <span className="text-[10px] text-slate-500">{c.sub}</span>
                    </div>
                  </div>
                </td>
                <td className="text-right py-2.5 px-2 tabular-nums text-slate-700">{c.users.toLocaleString()}</td>
                <td className="text-right py-2.5 px-2 tabular-nums text-slate-600">{c.pct}%</td>
                <td className={`text-right py-2.5 px-2 tabular-nums font-semibold ${c.scoreColor}`}>{c.avgScore.toFixed(2)}</td>
                <td className={`text-right py-2.5 pl-2 tabular-nums font-semibold ${c.engagedColor}`}>{c.engagedRate}%</td>
              </tr>
            );
          })}
          <tr className="border-t-2 border-slate-200 font-semibold">
            <td className="py-2.5 pr-2 text-slate-900 text-[11px]">Overall (All Patients)</td>
            <td className="text-right py-2.5 px-2 tabular-nums text-slate-900">72,439</td>
            <td className="text-right py-2.5 px-2 tabular-nums text-slate-700">100%</td>
            <td className="text-right py-2.5 px-2 tabular-nums text-slate-900">0.64</td>
            <td className="text-right py-2.5 pl-2 tabular-nums text-slate-900">38.2%</td>
          </tr>
        </tbody>
      </table>
    </div>
  </div>
);

// ─────────────────────────────────────────────────────────────────────────────
// 3. Top Drivers of Engagement (SHAP-style)
// ─────────────────────────────────────────────────────────────────────────────

const EngagementDrivers: React.FC = () => {
  const maxImpact = Math.max(...engagementDrivers.map((d) => d.impact));

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-sm font-semibold text-slate-900">3. Top Drivers of Engagement</h3>
      <p className="text-[11px] text-slate-500 mt-0.5">Features that most strongly increase or decrease engagement</p>

      <div className="mt-4 space-y-2.5">
        {engagementDrivers.map((d) => {
          const widthPct = (d.impact / maxImpact) * 100;
          const isPositive = d.dir === "up";
          return (
            <div key={d.label} className="flex items-center gap-3">
              <span className="text-[11px] text-slate-700 w-[170px] shrink-0 truncate" title={d.label}>
                {d.label}
              </span>
              <div className="flex-1 h-2.5 bg-slate-100 rounded-full overflow-hidden">
                <div
                  className={`h-full rounded-full ${isPositive ? "bg-emerald-500" : "bg-rose-500"}`}
                  style={{ width: `${widthPct}%` }}
                />
              </div>
              <span className={`text-[11px] font-semibold tabular-nums w-10 text-right ${isPositive ? "text-emerald-600" : "text-rose-600"}`}>
                {isPositive ? "+" : "−"}{d.impact.toFixed(2)}
              </span>
            </div>
          );
        })}
      </div>

      <div className="mt-4 flex items-center gap-4 text-[10px] text-slate-500 pt-3 border-t border-slate-100">
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-emerald-500" />
          <TrendingUp size={10} /> Increase engagement
        </span>
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-rose-500" />
          <TrendingDown size={10} /> Decrease engagement
        </span>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// 4. Engagement Trend Over Time
// ─────────────────────────────────────────────────────────────────────────────

const EngagementTrend: React.FC = () => {
  const W = 400, H = 180;
  const pad = { l: 40, r: 16, t: 18, b: 28 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;
  const yMin = 0.5;
  const yMax = 0.8;

  const xs = (i: number) => pad.l + (i / (engagementTrend.length - 1)) * innerW;
  const ys = (v: number) => pad.t + innerH - ((v - yMin) / (yMax - yMin)) * innerH;

  // Smooth curve
  const buildPath = (): string => {
    const pts = engagementTrend.map((d, i) => [xs(i), ys(d.value)] as [number, number]);
    if (pts.length === 0) return "";
    const t = 0.2;
    let path = `M ${pts[0][0]},${pts[0][1]}`;
    for (let i = 0; i < pts.length - 1; i++) {
      const p0 = pts[i - 1] ?? pts[i];
      const p1 = pts[i];
      const p2 = pts[i + 1];
      const p3 = pts[i + 2] ?? p2;
      const cp1x = p1[0] + (p2[0] - p0[0]) * t;
      const cp1y = p1[1] + (p2[1] - p0[1]) * t;
      const cp2x = p2[0] - (p3[0] - p1[0]) * t;
      const cp2y = p2[1] - (p3[1] - p1[1]) * t;
      path += ` C ${cp1x},${cp1y} ${cp2x},${cp2y} ${p2[0]},${p2[1]}`;
    }
    return path;
  };

  const yTicks = [0.5, 0.6, 0.7, 0.8];

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-sm font-semibold text-slate-900">4. Engagement Trend Over Time</h3>
      <p className="text-[11px] text-slate-500 mt-0.5">Average engagement score across all active patients</p>

      <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-auto mt-3" preserveAspectRatio="none">
        <defs>
          <linearGradient id="trend-fill" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor="#10b981" stopOpacity="0.18" />
            <stop offset="100%" stopColor="#10b981" stopOpacity="0" />
          </linearGradient>
        </defs>

        {yTicks.map((v) => (
          <g key={v}>
            <line x1={pad.l} x2={W - pad.r} y1={ys(v)} y2={ys(v)} stroke="#f1f5f9" />
            <text x={pad.l - 8} y={ys(v) + 3} textAnchor="end" fontSize="9" fill="#94a3b8">
              {v.toFixed(2)}
            </text>
          </g>
        ))}

        {/* Area fill */}
        <path
          d={`${buildPath()} L ${xs(engagementTrend.length - 1)} ${pad.t + innerH} L ${xs(0)} ${pad.t + innerH} Z`}
          fill="url(#trend-fill)"
        />
        {/* Line */}
        <path d={buildPath()} fill="none" stroke="#10b981" strokeWidth="2.5" strokeLinecap="round" />

        {/* Points */}
        {engagementTrend.map((d, i) => (
          <g key={d.date}>
            <circle cx={xs(i)} cy={ys(d.value)} r="3.5" fill="#fff" stroke="#10b981" strokeWidth="2" />
            <text x={xs(i)} y={H - 10} textAnchor="middle" fontSize="9" fill="#94a3b8">
              {d.date}
            </text>
          </g>
        ))}
      </svg>

      <div className="mt-2 flex items-center gap-2 text-[10px] text-slate-500">
        <TrendingUp size={11} className="text-emerald-500" />
        <span><span className="text-emerald-600 font-semibold">+17.7%</span> growth from Apr 1 → Jun 30</span>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// 5. KSA Region Breakdown
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// 5. KSA Region Breakdown (now in right rail — vertical layout)
// ─────────────────────────────────────────────────────────────────────────────

const RegionBreakdown: React.FC = () => {
  const maxPatients = Math.max(...regionBreakdown.map((r) => r.patients));

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-4">
      <div className="flex items-start gap-2 mb-3">
        <MapPin size={14} className="text-slate-500 mt-0.5 shrink-0" />
        <div>
          <h3 className="text-sm font-semibold text-slate-900">5. Engagement by KSA Region</h3>
          <p className="text-[11px] text-slate-500 mt-0.5">
            Geographic distribution of active patients
          </p>
        </div>
      </div>

      <div className="space-y-2.5">
        {regionBreakdown.map((r) => {
          const widthPct = (r.patients / maxPatients) * 100;
          return (
            <div
              key={r.region}
              className="border border-slate-100 rounded-lg p-3 hover:bg-slate-50/50 transition-colors"
            >
              {/* Header row: region name + engagement score */}
              <div className="flex items-center justify-between mb-1.5">
                <div className="flex items-center gap-2">
                  <span className={`h-2 w-2 rounded-full ${r.color}`} />
                  <span className="text-xs font-semibold text-slate-800">
                    {r.region}
                  </span>
                </div>
                <div className="flex items-center gap-1.5">
                  <span className="text-[10px] text-slate-500">Avg.</span>
                  <span className="text-xs font-semibold text-emerald-600 tabular-nums">
                    {r.avgEngagement.toFixed(2)}
                  </span>
                </div>
              </div>

              {/* Cities (truncated if long) */}
              <div className="text-[10px] text-slate-500 mb-2 truncate" title={r.city}>
                {r.city}
              </div>

              {/* Patient count + bar */}
              <div className="flex items-center gap-2">
                <div className="flex-1 h-1.5 bg-slate-100 rounded-full overflow-hidden">
                  <div
                    className={`h-full ${r.color}`}
                    style={{ width: `${widthPct}%` }}
                  />
                </div>
                <span className="text-[10px] font-semibold text-slate-700 tabular-nums whitespace-nowrap">
                  {r.patients.toLocaleString()}
                </span>
                <span className="text-[10px] text-slate-400 tabular-nums w-9 text-right">
                  {r.pct}%
                </span>
              </div>
            </div>
          );
        })}
      </div>

      {/* Total summary at bottom */}
      <div className="mt-3 pt-3 border-t border-slate-100 flex items-center justify-between text-[11px]">
        <span className="text-slate-500">Total active patients</span>
        <span className="font-semibold text-slate-900 tabular-nums">
          {regionBreakdown.reduce((sum, r) => sum + r.patients, 0).toLocaleString()}
        </span>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// 6. Top Engaged Patients (right rail)
// ─────────────────────────────────────────────────────────────────────────────

const TopEngagedPatients: React.FC<{ onView: (id: string) => void }> = ({ onView }) => (
  <div className="bg-white rounded-xl border border-slate-200 p-4">
    <h3 className="text-sm font-semibold text-slate-900">6. Top Engaged Patients</h3>
    <p className="text-[11px] text-slate-500 mt-0.5 mb-3">Patients with highest engagement scores</p>

    <div className="grid grid-cols-[1fr_auto_auto_auto] gap-x-2 text-[10px] text-slate-500 font-medium pb-2 border-b border-slate-100">
      <span>Patient</span>
      <span>Cluster</span>
      <span className="text-right">Score</span>
      <span className="text-right">Last Visit</span>
    </div>

    <div className="divide-y divide-slate-50">
      {topPatients.map((p) => {
        const theme = clusterThemes[p.cluster];
        return (
          <button
            key={p.id}
            onClick={() => onView(p.id)}
            className="grid grid-cols-[1fr_auto_auto_auto] gap-x-2 items-center py-2 text-left w-full hover:bg-slate-50 -mx-2 px-2 rounded"
          >
            <div className="flex flex-col min-w-0">
              <span className="text-[11px] font-semibold text-slate-800 truncate">{p.name}</span>
              <span className="text-[10px] text-slate-500 tabular-nums">{p.id}</span>
            </div>
            <span className={`h-5 w-5 rounded-full ${theme.bg} ${theme.text} flex items-center justify-center text-[10px] font-bold`}>
              {theme.letter}
            </span>
            <span className="text-[11px] font-bold text-emerald-600 tabular-nums text-right">{p.score.toFixed(2)}</span>
            <span className="text-[10px] text-slate-500 text-right whitespace-nowrap">{p.lastVisit}</span>
          </button>
        );
      })}
    </div>

    <button className="w-full mt-3 px-3 py-2 rounded-lg border border-slate-200 hover:bg-slate-50 text-xs font-medium text-slate-700 flex items-center justify-center gap-1">
      View All Engaged Patients <ChevronRight size={12} />
    </button>
  </div>
);

// ─────────────────────────────────────────────────────────────────────────────
// 7. Recommended Retention Programmes
// ─────────────────────────────────────────────────────────────────────────────
const RetentionProgrammes: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-4">
    <div className="flex items-center gap-2">
      <Sparkles size={14} className="text-emerald-500" />
      <h3 className="text-sm font-semibold text-slate-900">6. Recommended Programmes</h3>
    </div>
    <p className="text-[11px] text-slate-500 mt-0.5 mb-3">Suggested actions by engagement segment</p>

    <div className="space-y-3">
      {retentionProgrammes.map((r) => (
        <div key={r.band} className="border border-slate-100 rounded-lg p-3">
          <div className="flex items-center gap-2 mb-2">
            <span className={`h-2 w-2 rounded-full ${r.bandDot}`} />
            <span className="text-[11px] font-semibold text-slate-800">{r.band}</span>
          </div>
          <div className="flex items-center justify-between text-[10px]">
            <div>
              <span className="text-slate-500">Patients: </span>
              <span className="font-semibold text-slate-800 tabular-nums">{r.users.toLocaleString()}</span>
              <span className="text-slate-400 ml-1">({r.pct}%)</span>
            </div>
            <span className={`font-semibold ${r.impactColor}`}>{r.impact}</span>
          </div>
          <div className="mt-2">
            <span className={`inline-block px-2 py-0.5 rounded text-[10px] font-medium ${r.programmeColor}`}>
              {r.programme}
            </span>
          </div>
        </div>
      ))}
    </div>

    <button className="w-full mt-3 text-xs text-emerald-600 hover:text-emerald-700 font-medium flex items-center gap-1">
      Manage Retention Programmes <ChevronRight size={12} />
    </button>
  </div>
);

export default EngageUsersPage;