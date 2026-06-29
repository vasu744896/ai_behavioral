import React from "react";
import {
  ChevronRight,
  Calendar,
  Download,
  HelpCircle,
  Info,
  ArrowLeft,
  ArrowRight,
  CheckCircle2,
} from "lucide-react";
import { useNavigate } from "react-router-dom";

interface Props {
  dateRange?: { from: Date; to: Date };
}

// ─────────────────────────────────────────────────────────────────────────────
// MOCK DATA — replace with useModelRisk() once backend is ready.
// ─────────────────────────────────────────────────────────────────────────────

const modelHeader = [
  { label: "Model", value: "Drop-Off Risk v2.3", sub: "", badge: "Production" },
  { label: "Algorithm", value: "LightGBM", sub: "Gradient Boosting" },
  {
    label: "Target",
    value: "Drop-Off in next 30 days",
    sub: "No key product activity",
  },
  {
    label: "AUC-ROC",
    value: "0.86",
    sub: "Excellent",
    valueColor: "text-emerald-600",
  },
  {
    label: "PR-AUC",
    value: "0.71",
    sub: "Good",
    valueColor: "text-emerald-600",
  },
  { label: "Trained", value: "Jan 21, 2026", sub: "" },
  {
    label: "Data Window",
    value: "Apr 2 – Apr 30, 2026",
    sub: "60 days lookback",
  },
];

// Risk score distribution histogram (% of users in each score bucket)
const histogram = [
  { bucket: "0.0", pct: 4, color: "#10b981" },
  { bucket: "0.1", pct: 8, color: "#10b981" },
  { bucket: "0.2", pct: 14, color: "#84cc16" },
  { bucket: "0.3", pct: 19, color: "#84cc16" },
  { bucket: "0.4", pct: 17, color: "#facc15" },
  { bucket: "0.5", pct: 13, color: "#facc15" },
  { bucket: "0.6", pct: 10, color: "#fb923c" },
  { bucket: "0.7", pct: 7, color: "#fb923c" },
  { bucket: "0.8", pct: 5, color: "#ef4444" },
  { bucket: "0.9", pct: 3, color: "#ef4444" },
  { bucket: "1.0", pct: 2, color: "#dc2626" },
];

const distributionStats = [
  { label: "Users ≥ 0.70", value: "2,847", sub: "3.9% of total users" },
  { label: "Avg. Risk Score", value: "0.41" },
  { label: "Median Risk Score", value: "0.36" },
];

// Top SHAP drivers
const drivers = [
  { name: "No key action in first 3 sessions", impact: 0.42, dir: "increase" },
  { name: "Low feature exploration", impact: 0.31, dir: "increase" },
  { name: "Short total session time", impact: 0.18, dir: "increase" },
  { name: "No help / support used", impact: 0.11, dir: "increase" },
  { name: "Long gap after last session", impact: 0.1, dir: "increase" },
  { name: "Returned after first session", impact: 0.08, dir: "decrease" },
  { name: "Used search", impact: 0.07, dir: "decrease" },
];

// Risk by cluster
const clusters = [
  {
    code: "A",
    name: "Cluster A",
    sub: "Early Inaction",
    color: "bg-purple-100 text-purple-700",
    users: 18742,
    pctUsers: "25.6%",
    avgScore: 0.78,
    dropRate: "28.7%",
    scoreColor: "text-rose-600",
    dropColor: "text-rose-600",
  },
  {
    code: "B",
    name: "Cluster B",
    sub: "Setup Starters",
    color: "bg-emerald-100 text-emerald-700",
    users: 16901,
    pctUsers: "23.1%",
    avgScore: 0.56,
    dropRate: "14.2%",
    scoreColor: "text-amber-600",
    dropColor: "text-amber-600",
  },
  {
    code: "C",
    name: "Cluster C",
    sub: "Feature Seekers",
    color: "bg-amber-100 text-amber-700",
    users: 14532,
    pctUsers: "19.8%",
    avgScore: 0.34,
    dropRate: "7.1%",
    scoreColor: "text-emerald-600",
    dropColor: "text-emerald-600",
  },
  {
    code: "D",
    name: "Cluster D",
    sub: "Occasional Users",
    color: "bg-blue-100 text-blue-700",
    users: 11843,
    pctUsers: "16.2%",
    avgScore: 0.49,
    dropRate: "12.3%",
    scoreColor: "text-amber-600",
    dropColor: "text-amber-600",
  },
  {
    code: "E",
    name: "Cluster E",
    sub: "Support Seekers",
    color: "bg-rose-100 text-rose-700",
    users: 6210,
    pctUsers: "8.5%",
    avgScore: 0.63,
    dropRate: "17.8%",
    scoreColor: "text-rose-600",
    dropColor: "text-rose-600",
  },
  {
    code: "F",
    name: "Cluster F",
    sub: "Price Sensitive",
    color: "bg-orange-100 text-orange-700",
    users: 4211,
    pctUsers: "5.7%",
    avgScore: 0.61,
    dropRate: "16.4%",
    scoreColor: "text-rose-600",
    dropColor: "text-rose-600",
  },
];
const clusterTotals = {
  users: 72439,
  pctUsers: "100%",
  avgScore: 0.41,
  dropRate: "11.6%",
};

// AUC-ROC over time
const aucTrend = [
  { date: "Apr 1", val: 0.84 },
  { date: "Apr 15", val: 0.85 },
  { date: "Apr 30", val: 0.86 },
  { date: "May 15", val: 0.86 },
  { date: "May 31", val: 0.85 },
  { date: "Jun 15", val: 0.86 },
  { date: "Apr 30", val: 0.87 },
];

const modelDetails = [
  { label: "Model Type", value: "Binary Classification" },
  { label: "Framework", value: "LightGBM 4.1.0" },
  { label: "Features", value: "47" },
  { label: "Positive Class", value: "Will Drop Off (30 days)" },
  { label: "Training Data", value: "1,248,912 users" },
  { label: "Class Imbalance", value: "11.6% positive" },
];

// Top high-risk users (right column table)
const topRiskUsers = [
  {
    id: "U-1029381",
    clusterCode: "A",
    clusterColor: "bg-purple-100 text-purple-700",
    score: 0.97,
    last: "Apr 6, 2026",
  },
  {
    id: "U-1045562",
    clusterCode: "C",
    clusterColor: "bg-amber-100 text-amber-700",
    score: 0.95,
    last: "Apr 5, 2026",
  },
  {
    id: "U-1057712",
    clusterCode: "B",
    clusterColor: "bg-emerald-100 text-emerald-700",
    score: 0.94,
    last: "Apr 4, 2026",
  },
  {
    id: "U-1072210",
    clusterCode: "D",
    clusterColor: "bg-blue-100 text-blue-700",
    score: 0.91,
    last: "Apr 7, 2026",
  },
  {
    id: "U-1033412",
    clusterCode: "A",
    clusterColor: "bg-purple-100 text-purple-700",
    score: 0.89,
    last: "Apr 3, 2026",
  },
  // {
  //   id: "U-1088871",
  //   clusterCode: "E",
  //   clusterColor: "bg-rose-100 text-rose-700",
  //   score: 0.86,
  //   last: "Apr 6, 2026",
  // },
  // {
  //   id: "U-1012234",
  //   clusterCode: "B",
  //   clusterColor: "bg-emerald-100 text-emerald-700",
  //   score: 0.84,
  //   last: "Apr 8, 2026",
  // },
  // {
  //   id: "U-1090021",
  //   clusterCode: "F",
  //   clusterColor: "bg-orange-100 text-orange-700",
  //   score: 0.82,
  //   last: "Apr 5, 2026",
  // },
  // {
  //   id: "U-1008812",
  //   clusterCode: "C",
  //   clusterColor: "bg-amber-100 text-amber-700",
  //   score: 0.81,
  //   last: "Apr 2, 2026",
  // },
  // {
  //   id: "U-1065542",
  //   clusterCode: "D",
  //   clusterColor: "bg-blue-100 text-blue-700",
  //   score: 0.79,
  //   last: "Apr 4, 2026",
  // },
];

// Recommended CTA groups by risk band
const ctaBands = [
  {
    dot: "bg-rose-500",
    band: "Very High (≥ 0.90)",
    users: "642",
    pct: "0.9%",
    cta: "Onboarding Nudge",
    ctaColor: "bg-blue-50 text-blue-700",
    impact: "High",
    impactColor: "text-rose-600",
  },
  {
    dot: "bg-orange-500",
    band: "High (0.70 – 0.90)",
    users: "2,205",
    pct: "3.0%",
    cta: "Setup Assistance",
    ctaColor: "bg-emerald-50 text-emerald-700",
    impact: "High",
    impactColor: "text-rose-600",
  },
  {
    dot: "bg-amber-500",
    band: "Medium (0.40 – 0.70)",
    users: "19,431",
    pct: "26.8%",
    cta: "Feature Guidance",
    ctaColor: "bg-amber-50 text-amber-700",
    impact: "Medium",
    impactColor: "text-amber-600",
  },
  {
    dot: "bg-emerald-500",
    band: "Low (< 0.40)",
    users: "50,161",
    pct: "69.3%",
    cta: "Re-engagement",
    ctaColor: "bg-purple-50 text-purple-700",
    impact: "Low",
    impactColor: "text-emerald-600",
  },
];

// ─────────────────────────────────────────────────────────────────────────────

const ModelRiskPage: React.FC<Props> = () => {
  const navigate = useNavigate();
  return (
    <div className="space-y-5">
      {/* ── Breadcrumb + top actions ──────────────────────────────────── */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <nav className="text-xs text-slate-500 flex items-center gap-1.5">
          <span>Drop-Off Analysis</span>
          <ChevronRight size={12} className="text-slate-400" />
          <span className="text-slate-700">Model & Risk</span>
        </nav>
        <div className="flex items-center gap-2">
          <button
            onClick={() => navigate("/insight")}
            className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700"
          >
            <ArrowLeft size={13} className="text-slate-500" />
            Back to Insight Details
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

      {/* ── Header bar (model meta) ───────────────────────────────────── */}
      <div className="bg-white rounded-xl border border-slate-200 p-4">
        <div className="grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-7 gap-4">
          {modelHeader.map((h) => (
            <div key={h.label}>
              <div className="text-[11px] text-slate-500">{h.label}</div>
              <div
                className={`text-base font-bold mt-0.5 ${h.valueColor ?? "text-green-900"}`}
              >
                {h.value}
              </div>
              {h.sub && (
                <div className="text-[10px] text-slate-500 mt-0.5">{h.sub}</div>
              )}
              {h.badge && (
                <span className="inline-block mt-1 text-[10px] font-semibold uppercase tracking-wide text-emerald-700 bg-emerald-50 border border-emerald-200 px-1.5 py-0.5 rounded">
                  {h.badge}
                </span>
              )}
            </div>
          ))}
        </div>
      </div>

      {/* ── Main grid: left (charts) + right (users + cta) ───────────── */}
      <div className="grid grid-cols-1 xl:grid-cols-[1fr_500px] gap-5 items-start">
        {/* ────────────────────────  LEFT  ──────────────────────────── */}
        <div className="space-y-5">
          {/* Row 1: Risk Score Distribution + Risk by Cluster */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            <RiskDistributionCard />
            <RiskByClusterCard />
          </div>

          {/* Row 2: SHAP drivers + AUC trend */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            <DriversCard />
            <AucTrendCard />
          </div>
        </div>
        {/* ────────────────────────  RIGHT  ─────────────────────────── */}
        <div className="space-y-5 xl:sticky xl:top-4">
          <TopHighRiskUsersCard />
          <RecommendedCtaCard />
          <ModelDetailsCard />
        </div>
      </div>

      {/* ── Footer ──────────────────────────────────────────────────── */}
      <div className="bg-slate-50 border border-slate-200 rounded-xl px-4 py-3 flex items-center justify-between flex-wrap gap-2 text-[11px] text-slate-600">
        <div className="flex items-center gap-2">
          <Info size={12} className="text-slate-400" />
          Risk scores are recalculated daily using the latest user behaviour.
        </div>
        <div className="flex items-center gap-4">
          <span>Model Owner: Data Science Team</span>
          <span>Last Updated: Apr 28, 2026 08:30 AM</span>
          <button className="text-green-600 hover:text-green-700 font-medium flex items-center gap-1">
            View Model Monitoring <ChevronRight size={12} />
          </button>
        </div>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Sub-components
// ─────────────────────────────────────────────────────────────────────────────

const RiskDistributionCard: React.FC = () => {
  const W = 480;
  const H = 240;
  const pad = { l: 28, r: 12, t: 16, b: 36 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;
  const maxPct = Math.max(...histogram.map((h) => h.pct));
  const barW = innerW / histogram.length - 2;
  const ys = (p: number) => pad.t + innerH - (p / maxPct) * innerH;

  // Threshold position for "≥ 0.70" marker
  const thresholdX = pad.l + (7 / (histogram.length - 1)) * innerW;

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-sm font-semibold text-green-900">
        1. Risk Score Distribution
      </h3>
      <p className="text-xs text-slate-500 mt-0.5">
        Distribution of predicted drop-off risk scores across all users
      </p>

      <div className="flex items-start gap-5 mt-4 min-h-[300px]">
        <div className="flex-1 min-w-0">
          <svg
            viewBox={`0 0 ${W} ${H}`}
            preserveAspectRatio="none"
            className="w-full h-full min-h-[280px]"
          >
            {[0, 5, 10, 15, 20].map((v) => (
              <g key={v}>
                <line
                  x1={pad.l}
                  x2={W - pad.r}
                  y1={ys(v)}
                  y2={ys(v)}
                  stroke="#f1f5f9"
                />
                <text
                  x={pad.l - 4}
                  y={ys(v) + 3}
                  textAnchor="end"
                  fontSize="9"
                  fill="#94a3b8"
                >
                  {v}%
                </text>
              </g>
            ))}

            {histogram.map((b, i) => {
              const x = pad.l + i * (innerW / histogram.length) + 1;
              const y = ys(b.pct);
              const h = pad.t + innerH - y;
              return (
                <g key={b.bucket}>
                  <rect
                    x={x}
                    y={y}
                    width={barW}
                    height={h}
                    fill={b.color}
                    rx="2"
                  />
                  <text
                    x={x + barW / 2}
                    y={H - 18}
                    textAnchor="middle"
                    fontSize="9"
                    fill="#94a3b8"
                  >
                    {b.bucket}
                  </text>
                </g>
              );
            })}

            {/* Threshold line */}
            <line
              x1={thresholdX}
              x2={thresholdX}
              y1={pad.t}
              y2={pad.t + innerH}
              stroke="#dc2626"
              strokeWidth="1.5"
              strokeDasharray="4 3"
            />
            <rect
              x={thresholdX + 4}
              y={pad.t + 4}
              width="100"
              height="28"
              fill="#fef2f2"
              stroke="#fecaca"
              rx="4"
            />
            <text
              x={thresholdX + 10}
              y={pad.t + 16}
              fontSize="9"
              fill="#7f1d1d"
              fontWeight="600"
            >
              High Risk Threshold
            </text>
            <text
              x={thresholdX + 10}
              y={pad.t + 27}
              fontSize="9"
              fill="#7f1d1d"
            >
              ≥ 0.70
            </text>

            <text
              x={W / 2}
              y={H - 4}
              textAnchor="middle"
              fontSize="10"
              fill="#64748b"
            >
              Predicted Risk Score (LightGBM)
            </text>
            <text
              x={10}
              y={H / 2}
              fontSize="10"
              fill="#64748b"
              transform={`rotate(-90 10 ${H / 2})`}
              textAnchor="middle"
            >
              % of Users
            </text>
          </svg>
        </div>

        <div className="w-[140px] shrink-0 space-y-4">
          {distributionStats.map((s) => (
            <div key={s.label}>
              <div className="text-[11px] text-slate-500">{s.label}</div>
              <div className="text-xl font-bold text-green-900 mt-0.5 tabular-nums">
                {s.value}
              </div>
              {s.sub && (
                <div className="text-[10px] text-slate-500 mt-0.5">{s.sub}</div>
              )}
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

const RiskByClusterCard: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-5">
    <h3 className="text-sm font-semibold text-green-900">2. Risk by Cluster</h3>
    <p className="text-xs text-slate-500 mt-0.5">
      Average risk score and drop-off rate by behavioural cluster
    </p>

    <div className="overflow-x-auto mt-4">
      <table className="w-full text-xs">
        <thead>
          <tr className="text-left text-[11px] text-slate-500 font-medium border-b border-slate-100">
            <th className="pb-2 pr-3">Cluster</th>
            <th className="pb-2 pr-3 text-right">Users</th>
            <th className="pb-2 pr-3 text-right">% of Users</th>
            <th className="pb-2 pr-3 text-right">Avg. Risk Score</th>
            <th className="pb-2 pr-3 text-right">Drop-Off Rate</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {clusters.map((c) => (
            <tr key={c.code} className="text-slate-700">
              <td className="py-2.5 pr-3">
                <div className="flex items-center gap-2">
                  <span
                    className={`h-6 w-6 rounded-full flex items-center justify-center text-[11px] font-bold ${c.color}`}
                  >
                    {c.code}
                  </span>
                  <div>
                    <div className="text-xs font-medium text-slate-800">
                      {c.name}
                    </div>
                    <div className="text-[10px] text-slate-500">{c.sub}</div>
                  </div>
                </div>
              </td>
              <td className="py-2.5 pr-3 text-right tabular-nums">
                {c.users.toLocaleString()}
              </td>
              <td className="py-2.5 pr-3 text-right tabular-nums">
                {c.pctUsers}
              </td>
              <td
                className={`py-2.5 pr-3 text-right font-semibold tabular-nums ${c.scoreColor}`}
              >
                {c.avgScore.toFixed(2)}
              </td>
              <td
                className={`py-2.5 pr-3 text-right font-semibold tabular-nums ${c.dropColor}`}
              >
                {c.dropRate}
              </td>
            </tr>
          ))}
          <tr className="text-slate-700 border-t border-slate-200 bg-slate-50/50">
            <td className="py-2.5 pr-3 text-xs font-semibold text-slate-700">
              <span className="inline-flex items-center gap-1.5">
                Overall (All Users)
                <span className="group relative inline-flex">
                  <HelpCircle size={13} className="text-slate-400 hover:text-slate-600 cursor-help" />
                  <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 bottom-full mb-1.5 z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
                    All patients evaluated by the drop-off risk model in the selected modelling window.
                    <span className="absolute -bottom-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
                  </span>
                </span>
              </span>
            </td>
            <td className="py-2.5 pr-3 text-right font-semibold tabular-nums">
              {clusterTotals.users.toLocaleString()}
            </td>
            <td className="py-2.5 pr-3 text-right font-semibold tabular-nums">
              {clusterTotals.pctUsers}
            </td>
            <td className="py-2.5 pr-3 text-right font-semibold tabular-nums text-green-900">
              {clusterTotals.avgScore.toFixed(2)}
            </td>
            <td className="py-2.5 pr-3 text-right font-semibold tabular-nums text-green-900">
              {clusterTotals.dropRate}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
  </div>
);

const DriversCard: React.FC = () => {
  const maxImpact = Math.max(...drivers.map((d) => d.impact));

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-sm font-semibold text-green-900">
        3. Top Drivers of Drop-Off Risk (Global)
      </h3>
      <p className="text-xs text-slate-500 mt-0.5">
        SHAP summary — features driving risk across the population
      </p>

      <div className="flex items-stretch gap-4 mt-4">
        <div className="flex-1 min-w-0 space-y-1.5">
          {drivers.map((d) => {
            const widthPct = (d.impact / maxImpact) * 100;
            const isUp = d.dir === "increase";
            return (
              <div
                key={d.name}
                className="grid grid-cols-12 items-center gap-3"
              >
                <span className="col-span-6 text-xs text-slate-700 truncate">
                  {d.name}
                </span>
                <div className="col-span-5 h-2.5 bg-slate-100 rounded-full overflow-hidden">
                  <div
                    className={`h-full rounded-full ${isUp ? "bg-rose-500" : "bg-emerald-500"}`}
                    style={{ width: `${widthPct}%` }}
                  />
                </div>
                <span
                  className={`col-span-1 text-right text-[11px] font-semibold tabular-nums ${isUp ? "text-rose-600" : "text-emerald-600"
                    }`}
                >
                  {isUp ? "+" : "-"}
                  {d.impact.toFixed(2)}
                </span>
              </div>
            );
          })}
        </div>

        {/* Right-hand callouts */}
        <div className="w-[110px] shrink-0 space-y-3">
          <div className="bg-rose-50 border border-rose-200 rounded-lg p-2 text-center">
            <div className="text-[10px] font-semibold text-rose-700">
              Increase
            </div>
            <div className="text-[10px] text-rose-700">risk of</div>
            <div className="text-[10px] text-rose-700">drop-off</div>
          </div>
          <div className="bg-emerald-50 border border-emerald-200 rounded-lg p-2 text-center">
            <div className="text-[10px] font-semibold text-emerald-700">
              Decrease
            </div>
            <div className="text-[10px] text-emerald-700">risk of</div>
            <div className="text-[10px] text-emerald-700">drop-off</div>
          </div>
        </div>
      </div>

      <div className="text-center text-[10px] text-slate-500 mt-3">
        Mean |SHAP value|
      </div>

      <div className="mt-3 px-3 py-2 bg-slate-50 border border-slate-100 rounded-md text-[11px] text-slate-600 flex items-start gap-1.5">
        <Info size={11} className="text-slate-400 mt-0.5 shrink-0" />
        SHAP values show the impact of each feature on increasing (red) or
        decreasing (green) risk.
      </div>
    </div>
  );
};

const AucTrendCard: React.FC = () => {
  const W = 480;
  const H = 240;
  const pad = { l: 32, r: 12, t: 16, b: 36 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;
  const minV = 0.7;
  const maxV = 1.0;
  const xs = (i: number) =>
    pad.l + (i / Math.max(1, aucTrend.length - 1)) * innerW;
  const ys = (v: number) => pad.t + ((maxV - v) / (maxV - minV)) * innerH;
  const path = aucTrend
    .map((p, i) => `${i === 0 ? "M" : "L"} ${xs(i)} ${ys(p.val)}`)
    .join(" ");

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-sm font-semibold text-green-900">
        4. Risk Performance Over Time
      </h3>
      <p className="text-xs text-slate-500 mt-0.5">
        Model performance (AUC-ROC) trend
      </p>

      <svg
        viewBox={`0 0 ${W} ${H}`}
        preserveAspectRatio="none"
        className="w-full h-[320px] mt-3"
      >
        {[0.7, 0.8, 0.9, 1.0].map((v) => (
          <g key={v}>
            <line
              x1={pad.l}
              x2={W - pad.r}
              y1={ys(v)}
              y2={ys(v)}
              stroke="#f1f5f9"
            />
            <text
              x={pad.l - 6}
              y={ys(v) + 3}
              textAnchor="end"
              fontSize="9"
              fill="#94a3b8"
            >
              {v.toFixed(2)}
            </text>
          </g>
        ))}

        <path d={path} fill="none" stroke="#10b981" strokeWidth="2" />
        {aucTrend.map((p, i) => (
          <g key={p.date}>
            <circle cx={xs(i)} cy={ys(p.val)} r="3" fill="#10b981" />
            <text
              x={xs(i)}
              y={H - 16}
              textAnchor="middle"
              fontSize="9"
              fill="#94a3b8"
            >
              {p.date}
            </text>
          </g>
        ))}
        <text
          x={W / 2}
          y={H - 2}
          textAnchor="middle"
          fontSize="10"
          fill="#64748b"
        >
          AUC-ROC (Validation)
        </text>
      </svg>

      <div className="mt-3 px-3 py-2 bg-emerald-50 border border-emerald-200 rounded-md text-[11px] text-emerald-700 flex items-start gap-1.5">
        <CheckCircle2 size={12} className="mt-0.5 shrink-0" />
        Model performance is stable and within expected range.
      </div>
    </div>
  );
};

const ModelDetailsCard: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-5">
    <h3 className="text-sm font-semibold text-green-900">7. Model Details</h3>

    <div className="grid grid-cols-2 lg:grid-cols-3 gap-x-6 gap-y-4 mt-4">
      {modelDetails.map((d) => (
        <div key={d.label}>
          <div className="text-[11px] text-slate-500">{d.label}</div>
          <div className="text-xs font-semibold text-slate-800 mt-0.5">
            {d.value}
          </div>
        </div>
      ))}
    </div>

    <button className="mt-4 text-xs font-medium text-green-600 hover:text-green-700 flex items-center gap-1">
      View Full Model Card <ArrowRight size={12} />
    </button>
  </div>
);

const TopHighRiskUsersCard: React.FC = () => {
  const navigate = useNavigate();
  return (
    <div className="bg-white rounded-xl border border-slate-200 p-4">
      <h3 className="text-sm font-semibold text-green-900">
        5. Top High Risk Users
      </h3>
      <p className="text-[11px] text-slate-500 mt-0.5">
        Users with highest predicted drop-off risk
      </p>

      <div className="overflow-x-auto mt-3">
        <table className="w-full text-xs">
          <thead>
            <tr className="text-left text-[10px] text-slate-500 font-medium border-b border-slate-100">
              <th className="pb-2 pr-2">User ID</th>
              <th className="pb-2 pr-2">Cluster</th>
              <th className="pb-2 pr-2 text-right">Risk Score</th>
              <th className="pb-2 pr-2">Last Active</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            {topRiskUsers.map((u) => (
              <tr key={u.id} className="text-slate-700">
                <td className="py-2 pr-2 font-medium text-slate-800 tabular-nums">
                  {u.id}
                </td>
                <td className="py-2 pr-2">
                  <span
                    className={`inline-flex items-center justify-center h-5 w-5 rounded-full text-[10px] font-bold ${u.clusterColor}`}
                  >
                    {u.clusterCode}
                  </span>
                </td>
                <td className="py-2 pr-2 text-right font-semibold text-rose-600 tabular-nums">
                  {u.score.toFixed(2)}
                </td>
                <td className="py-2 pr-2 text-slate-500 whitespace-nowrap">
                  {u.last}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <button
        onClick={() => navigate("/users")}
        className="w-full mt-3 px-3 py-2 rounded-lg border border-purple-200 bg-white hover:bg-purple-50 text-xs font-medium text-purple-700 flex items-center justify-center gap-1"
      >
        View All High Risk Users <ArrowRight size={12} />
      </button>
    </div>
  );
};

const RecommendedCtaCard: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-4">
    <h3 className="text-sm font-semibold text-green-900">
      6. Recommended CTA Groups{" "}
      <span className="text-[11px] font-normal text-slate-500">
        (from Model + Clusters)
      </span>
    </h3>
    <p className="text-[11px] text-slate-500 mt-0.5">
      Suggested next best actions by risk segment
    </p>

    <div className="mt-3">
      <div className="grid grid-cols-12 text-[10px] font-medium text-slate-500 pb-2 border-b border-slate-100">
        <span className="col-span-4">Risk Band</span>
        <span className="col-span-2 text-right">Users</span>
        <span className="col-span-2 text-right">% of Users</span>
        <span className="col-span-3 pl-2">Recommended CTA</span>
        <span className="col-span-1 text-right">Impact</span>
      </div>
      <div className="divide-y divide-slate-100">
        {ctaBands.map((c) => (
          <div
            key={c.band}
            className="grid grid-cols-12 py-2.5 items-center gap-1"
          >
            <span className="col-span-4 flex items-center gap-1.5">
              <span className={`h-1.5 w-1.5 rounded-full ${c.dot}`} />
              <span className="text-[11px] text-slate-700">{c.band}</span>
            </span>
            <span className="col-span-2 text-right text-xs font-medium text-slate-800 tabular-nums">
              {c.users}
            </span>
            <span className="col-span-2 text-right text-xs text-slate-600 tabular-nums">
              {c.pct}
            </span>
            <span className="col-span-3 pl-2">
              <span
                className={`inline-block px-2 py-0.5 rounded-md text-[10px] font-medium ${c.ctaColor}`}
              >
                {c.cta}
              </span>
            </span>
            <span
              className={`col-span-1 text-right text-[11px] font-semibold ${c.impactColor}`}
            >
              {c.impact}
            </span>
          </div>
        ))}
      </div>
    </div>

    <button className="mt-3 text-xs font-medium text-green-600 hover:text-green-700 flex items-center gap-1">
      Manage CTA Groups <ArrowRight size={12} />
    </button>
  </div>
);

export default ModelRiskPage;
