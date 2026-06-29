import React from "react";
import { useNavigate } from "react-router-dom";
import {
  ChevronRight,
  Download,
  HelpCircle,
  Info,
  Users as UsersIcon,
  Activity,
  ArrowLeft,
  TrendingUp,
  UserPlus,
  Calendar,
  Sparkles,
  Clock,
} from "lucide-react";

interface Props {
  dateRange?: { from: Date; to: Date };
}

// ─────────────────────────────────────────────────────────────────────────────
// Mock data
// ─────────────────────────────────────────────────────────────────────────────

const headlineCards = [
  {
    label: "Monthly Active Patients",
    value: "56,842",
    sub: "Total active in period",
    valueColor: "text-slate-900",
    icon: UsersIcon,
    iconBg: "bg-blue-50",
    iconColor: "text-blue-600",
  },
  {
    label: "Growth (2Y)",
    value: "+48.8%",
    sub: "vs. 2 years ago",
    valueColor: "text-emerald-600",
    icon: TrendingUp,
    iconBg: "bg-emerald-50",
    iconColor: "text-emerald-600",
  },
  {
    label: "Retention",
    value: "74%",
    sub: "30-day return rate",
    valueColor: "text-slate-900",
    icon: Activity,
    iconBg: "bg-violet-50",
    iconColor: "text-violet-600",
  },
];

// 2-year monthly trend data (24 months, May 2024 → May 2026)
const trend2Years = [
  { month: "May '24", users: 38200 },
  { month: "Jun '24", users: 39450 },
  { month: "Jul '24", users: 40800 },
  { month: "Aug '24", users: 41200 },
  { month: "Sep '24", users: 42100 },
  { month: "Oct '24", users: 42950 },
  { month: "Nov '24", users: 43500 },
  { month: "Dec '24", users: 43800 },
  { month: "Jan '25", users: 44600 },
  { month: "Feb '25", users: 45400 },
  { month: "Mar '25", users: 46300 },
  { month: "Apr '25", users: 47200 },
  { month: "May '25", users: 48100 },
  { month: "Jun '25", users: 49000 },
  { month: "Jul '25", users: 50100 },
  { month: "Aug '25", users: 51000 },
  { month: "Sep '25", users: 51900 },
  { month: "Oct '25", users: 52700 },
  { month: "Nov '25", users: 53400 },
  { month: "Dec '25", users: 54000 },
  { month: "Jan '26", users: 54800 },
  { month: "Feb '26", users: 55400 },
  { month: "Mar '26", users: 55900 },
  { month: "Apr '26", users: 56400 },
  { month: "May '26", users: 56842 },
];

// User Segments (from wireframe)
const userSegments = [
  {
    label: "New Patients",
    range: "0–7 Days",
    pct: 8,
    users: 4547,
    color: "bg-emerald-500",
    bg: "bg-emerald-50",
    text: "text-emerald-700",
    icon: UserPlus,
  },
  {
    label: "Recent Patients",
    range: "8–30 Days",
    pct: 12,
    users: 6821,
    color: "bg-blue-500",
    bg: "bg-blue-50",
    text: "text-blue-700",
    icon: Calendar,
  },
  {
    label: "Established Patients",
    range: "1–6 Months",
    pct: 40,
    users: 22737,
    color: "bg-violet-500",
    bg: "bg-violet-50",
    text: "text-violet-700",
    icon: Clock,
  },
  {
    label: "Long-term Patients",
    range: "6+ Months",
    pct: 40,
    users: 22737,
    color: "bg-amber-500",
    bg: "bg-amber-50",
    text: "text-amber-700",
    icon: Sparkles,
  },
];

// ─────────────────────────────────────────────────────────────────────────────
// Main Page
// ─────────────────────────────────────────────────────────────────────────────

const ActiveUsersPage: React.FC<Props> = () => {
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

      {/* ── Headline cards (3 across) ─────────────────────────────────── */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        {headlineCards.map((c) => {
          const Icon = c.icon;
          return (
            <div
              key={c.label}
              className="bg-white rounded-xl border border-slate-200 p-5"
            >
              <div className="flex items-start gap-3">
                <div
                  className={`h-11 w-11 rounded-lg ${c.iconBg} flex items-center justify-center shrink-0`}
                >
                  <Icon size={20} className={c.iconColor} />
                </div>
                <div className="flex-1 min-w-0">
                  <div className="text-xs text-slate-500">{c.label}</div>
                  <div
                    className={`text-3xl font-bold mt-1 tabular-nums ${c.valueColor}`}
                  >
                    {c.value}
                  </div>
                  <div className="text-[11px] text-slate-500 mt-1">{c.sub}</div>
                </div>
              </div>
            </div>
          );
        })}
      </div>

      {/* ── Main grid: 2Y trend (left, wider) + User segments (right) ── */}
      <div className="grid grid-cols-1 lg:grid-cols-[2fr_1fr] gap-5 items-start">
        <TwoYearTrendChart data={trend2Years} />
        <UserSegmentsCard segments={userSegments} />
      </div>

      {/* ── Footer note ───────────────────────────────────────────────── */}
      <div className="bg-slate-50 border border-slate-200 rounded-xl px-4 py-3 flex items-center justify-between flex-wrap gap-2 text-[11px] text-slate-600">
        <div className="flex items-center gap-2">
          <Info size={12} className="text-slate-400" />
          Active Patients are unique patients with at least one session in the selected period. Segments are based on first-seen date.
        </div>
        <div className="flex items-center gap-4">
          <span>Last sync: 13 May 2026, 19:39 AST</span>
          <button className="text-blue-600 hover:text-blue-700 font-medium flex items-center gap-1">
            View methodology <ChevronRight size={12} />
          </button>
        </div>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// 2-Year Trend Chart (smooth area line)
// ─────────────────────────────────────────────────────────────────────────────

const TwoYearTrendChart: React.FC<{ data: typeof trend2Years }> = ({ data }) => {
  const W = 720;
  const H = 320;
  const pad = { l: 50, r: 20, t: 20, b: 40 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;

  const values = data.map((d) => d.users);
  const yMin = Math.floor(Math.min(...values) / 5000) * 5000;
  const yMax = Math.ceil(Math.max(...values) / 5000) * 5000;

  const xs = (i: number) => pad.l + (i / (data.length - 1)) * innerW;
  const ys = (v: number) =>
    pad.t + innerH - ((v - yMin) / (yMax - yMin)) * innerH;

  // Smooth bezier curve
  const buildPath = (): string => {
    const pts = data.map((d, i) => [xs(i), ys(d.users)] as [number, number]);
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

  // 5 evenly-spaced y-axis ticks
  const yTicks = Array.from(
    { length: 5 },
    (_, i) => yMin + ((yMax - yMin) * i) / 4
  );

  // Show every Nth x-axis label so they don't crowd (~8 labels across 25 months)
  const xLabelStride = Math.ceil(data.length / 8);

  // Growth markers
  const firstValue = data[0].users;
  const lastValue = data[data.length - 1].users;
  const growthPct = ((lastValue - firstValue) / firstValue) * 100;

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <div className="flex items-start justify-between mb-1 flex-wrap gap-2">
        <div>
          <h3 className="text-base font-semibold text-slate-900">Trend (2 Years)</h3>
          <p className="text-xs text-slate-500 mt-0.5">
            Monthly active patients from{" "}
            <span className="font-medium text-slate-700">{data[0].month}</span> to{" "}
            <span className="font-medium text-slate-700">
              {data[data.length - 1].month}
            </span>
          </p>
        </div>
        <div className="flex items-center gap-2 px-2.5 py-1 rounded-full bg-emerald-50 border border-emerald-200">
          <TrendingUp size={12} className="text-emerald-600" />
          <span className="text-xs font-semibold text-emerald-700 tabular-nums">
            +{growthPct.toFixed(1)}% over 2 years
          </span>
        </div>
      </div>

      <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-auto mt-3">
        <defs>
          <linearGradient id="active-trend-fill" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor="#3b82f6" stopOpacity="0.22" />
            <stop offset="100%" stopColor="#3b82f6" stopOpacity="0" />
          </linearGradient>
        </defs>

        {/* Y-axis grid lines + labels */}
        {yTicks.map((v) => (
          <g key={v}>
            <line
              x1={pad.l}
              x2={W - pad.r}
              y1={ys(v)}
              y2={ys(v)}
              stroke="#f1f5f9"
            />
            <text
              x={pad.l - 8}
              y={ys(v) + 4}
              textAnchor="end"
              fontSize="10"
              fill="#94a3b8"
            >
              {v >= 1000 ? `${(v / 1000).toFixed(0)}K` : v}
            </text>
          </g>
        ))}

        {/* Area fill */}
        <path
          d={`${buildPath()} L ${xs(data.length - 1)} ${pad.t + innerH} L ${xs(0)} ${pad.t + innerH} Z`}
          fill="url(#active-trend-fill)"
        />

        {/* Line */}
        <path
          d={buildPath()}
          fill="none"
          stroke="#3b82f6"
          strokeWidth="2.5"
          strokeLinecap="round"
          strokeLinejoin="round"
        />

        {/* Points (smaller for 25 months, larger for endpoints) */}
        {data.map((d, i) => {
          const isEndpoint = i === 0 || i === data.length - 1;
          return (
            <circle
              key={d.month}
              cx={xs(i)}
              cy={ys(d.users)}
              r={isEndpoint ? 4 : 2.5}
              fill="#fff"
              stroke="#3b82f6"
              strokeWidth={isEndpoint ? 2.5 : 1.5}
            />
          );
        })}

        {/* Endpoint value annotations */}
        <text
          x={xs(0)}
          y={ys(firstValue) - 12}
          textAnchor="start"
          fontSize="10"
          fontWeight="600"
          fill="#3b82f6"
          className="tabular-nums"
        >
          {(firstValue / 1000).toFixed(1)}K
        </text>
        <text
          x={xs(data.length - 1) - 4}
          y={ys(lastValue) - 12}
          textAnchor="end"
          fontSize="10"
          fontWeight="600"
          fill="#3b82f6"
          className="tabular-nums"
        >
          {(lastValue / 1000).toFixed(1)}K
        </text>

        {/* X-axis labels (sparse) */}
        {data.map((d, i) => {
          if (i % xLabelStride !== 0 && i !== data.length - 1) return null;
          return (
            <text
              key={d.month}
              x={xs(i)}
              y={H - 14}
              textAnchor="middle"
              fontSize="10"
              fill="#94a3b8"
            >
              {d.month}
            </text>
          );
        })}
      </svg>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// User Segments Card (right rail)
// ─────────────────────────────────────────────────────────────────────────────

const UserSegmentsCard: React.FC<{
  segments: typeof userSegments;
}> = ({ segments }) => {
  const total = segments.reduce((sum, s) => sum + s.users, 0);

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <div className="flex items-start justify-between mb-1">
        <div>
          <h3 className="text-base font-semibold text-slate-900">Patient Segments</h3>
          <p className="text-xs text-slate-500 mt-0.5">
            Lifecycle breakdown by tenure
          </p>
        </div>
      </div>

      {/* Stacked horizontal bar (visual summary) */}
      <div className="mt-4 flex h-2.5 rounded-full overflow-hidden">
        {segments.map((s) => (
          <div
            key={s.label}
            className={s.color}
            style={{ width: `${s.pct}%` }}
            title={`${s.label}: ${s.pct}%`}
          />
        ))}
      </div>

      {/* Segment list */}
      <div className="mt-4 space-y-3">
        {segments.map((s) => {
          const Icon = s.icon;
          return (
            <div
              key={s.label}
              className="flex items-center gap-3 p-2.5 rounded-lg hover:bg-slate-50 transition-colors cursor-help"
              title={`${s.label} (${s.range}): ${s.users.toLocaleString()} users — ${s.pct}% of active`}
            >
              <div
                className={`h-9 w-9 rounded-lg ${s.bg} flex items-center justify-center shrink-0`}
              >
                <Icon size={16} className={s.text} />
              </div>
              <div className="flex-1 min-w-0">
                <div className="flex items-baseline justify-between gap-2">
                  <span className="text-sm font-semibold text-slate-800">
                    {s.label}
                  </span>
                  <span className="text-sm font-bold text-slate-900 tabular-nums">
                    {s.pct}%
                  </span>
                </div>
                <div className="flex items-baseline justify-between gap-2 mt-0.5">
                  <span className="text-[11px] text-slate-500">{s.range}</span>
                  <span className="text-[11px] text-slate-500 tabular-nums">
                    {s.users.toLocaleString()} patients
                  </span>
                </div>
              </div>
            </div>
          );
        })}
      </div>

      {/* Total footer */}
      <div className="mt-4 pt-3 border-t border-slate-200 flex items-center justify-between">
        <span className="text-xs text-slate-500">Total active</span>
        <span className="text-sm font-bold text-slate-900 tabular-nums">
          {total.toLocaleString()}
        </span>
      </div>
    </div>
  );
};

export default ActiveUsersPage;