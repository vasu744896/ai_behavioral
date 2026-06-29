import React, { useState } from "react";
import {
  ArrowLeft,
  Share2,
  Bookmark,
  ShieldCheck,
  ChevronRight,
  ArrowRight,
  Info,
  UserCircle2,
  CalendarDays,
  ClipboardList,
  CreditCard,
  MapPin,
  Smartphone,
  Languages,
  Lightbulb,
  HelpCircle,
  FileText,
  Bell,
} from "lucide-react";
import { useNavigate } from "react-router-dom";

interface InsightDetailPageProps {
  onBack: () => void;
}

// ─────────────────────────────────────────────────────────────────────────────
// MOCK DATA
// ─────────────────────────────────────────────────────────────────────────────

const headlineMetrics = [
  { label: "Users Affected", value: "8,946", sub: "58.4% of drop-offs" },
  {
    label: "Drop-off Rate (Affected)",
    value: "72.1%",
    sub: "vs 22.4% in other users",
  },
  { label: "Relative Risk", value: "3.21x", sub: "Higher risk to drop-off" },
  { label: "Return Rate (7 Days)", value: "46.8%", sub: "Of affected users" },
];

const keyActionBars = [
  { label: "No Key Action", n: 8946, pct: 72.1, color: "#ef4444" },
  { label: "Key Action Performed", n: 6344, pct: 22.4, color: "#10b981" },
];

const cohortSeries = [
  { day: 1, noAction: 18.2, withAction: 6.5 },
  { day: 3, noAction: 38.7, withAction: 12.6 },
  { day: 7, noAction: 54.6, withAction: 16.9 },
  { day: 14, noAction: 62.1, withAction: 19.3 },
  { day: 21, noAction: 66.3, withAction: 20.8 },
  { day: 30, noAction: 72.1, withAction: 22.4 },
];

const keyDrivers = [
  {
    n: 1,
    icon: UserCircle2,
    iconColor: "text-blue-500",
    iconBg: "bg-blue-50",
    title: "No key action in first 3 sessions",
    risk: "3.2x higher risk",
    sub: "72.1% vs 22.4%",
  },
  {
    n: 2,
    icon: CalendarDays,
    iconColor: "text-amber-500",
    iconBg: "bg-amber-50",
    title: "Multiple attempts on same screen",
    risk: "2.1x higher risk",
    sub: "64.3% vs 30.9%",
  },
  {
    n: 3,
    icon: ClipboardList,
    iconColor: "text-violet-500",
    iconBg: "bg-violet-50",
    title: "Complex forms with 5+ fields",
    risk: "1.6x higher risk",
    sub: "58.7% vs 36.2%",
  },
];

const segments = [
  {
    icon: UserCircle2,
    iconBg: "bg-emerald-50",
    iconColor: "text-emerald-600",
    label: "Cluster A - Early Inaction Users",
    metric: "No key actions in first 3 sessions",
    value: "42.3%",
  },
  {
    icon: MapPin,
    iconBg: "bg-blue-50",
    iconColor: "text-blue-600",
    label: "Cluster B - Complex Flow Users",
    metric: "Many steps no conversion",
    value: "24.7%",
  },
  {
    icon: Smartphone,
    iconBg: "bg-violet-50",
    iconColor: "text-violet-600",
    label: "Cluster C - Error Prone Users",
    metric: "Errors of validation issues",
    value: "16.3%",
  },
  {
    icon: Languages,
    iconBg: "bg-amber-50",
    iconColor: "text-amber-600",
    label: "Cluster D - Price Sensitive Users",
    metric: "Drop-off at Payment Step",
    value: "9.8%",
  },
];

const recommendedActions = [
  {
    icon: Lightbulb,
    title: "Simplify onboarding",
    sub: "Reduce time to first key action with guided in-app tours.",
  },
  {
    icon: Bell,
    title: "Add early contextual nudges",
    sub: "Prompt users to take the key action in the first 3 sessions.",
  },
  {
    icon: FileText,
    title: "Reduce form complexity",
    sub: "Simplify forms and reduce fields where possible.",
  },
  {
    icon: HelpCircle,
    title: "Trigger smart nudges for inactivity",
    sub: "Re-engage users who haven't taken action early.",
  },
];

// ─────────────────────────────────────────────────────────────────────────────

const InsightDetailPage: React.FC<InsightDetailPageProps> = ({ onBack }) => {
  const navigate = useNavigate();

  return (
    <div className="space-y-5">
      {/* ── Action buttons row ─────────────────────────────────────────── */}
      <div className="flex items-center justify-end gap-2">
        <button
          onClick={() => navigate("/dropoff")}
          className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700"
        >
          <ArrowLeft size={13} className="text-slate-500" />
          Back to Overview
        </button>
        <button className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 text-xs font-medium text-slate-700 hover:bg-slate-50">
          <Share2 size={13} /> Share
        </button>
        <button className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 text-xs font-medium text-slate-700 hover:bg-slate-50">
          <Bookmark size={13} /> Save Insight
        </button>
      </div>

      {/* ── Headline card ──────────────────────────────────────────────── */}
      <div className="bg-white rounded-xl border border-slate-200 p-5">
        <div className="flex items-start gap-4 flex-wrap">
          <div className="h-12 w-12 rounded-full bg-emerald-50 flex items-center justify-center shrink-0">
            <UserCircle2 size={22} className="text-emerald-600" />
          </div>
          <div className="flex-1 min-w-[280px]">
            <span className="inline-block text-[10px] font-semibold uppercase tracking-wider text-red-700 bg-red-100 border border-red-200 px-1.5 py-0.5 rounded">
              High Priority
            </span>
            <h2 className="text-lg font-semibold text-slate-900 mt-1.5">
              Early Inaction Drives Drop-off
            </h2>
            <p className="text-sm text-slate-600 mt-1 max-w-2xl">
              Users who don't perform a key action within their first 3 sessions
              are <span className="font-semibold text-slate-800">3.2x</span>{" "}
              more likely to abandon.
            </p>
            <button className="mt-3 inline-flex items-center gap-1.5 text-xs font-medium text-blue-600 bg-blue-50 px-2.5 py-1 rounded-md hover:bg-blue-100">
              <Info size={11} /> Data-driven insight from behavioral analysis
            </button>
          </div>
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-x-8 gap-y-3">
            {headlineMetrics.map((m) => (
              <div key={m.label}>
                <div className="text-xs text-slate-500">{m.label}</div>
                <div className="text-2xl font-semibold text-slate-900 mt-0.5 tabular-nums">
                  {m.value}
                </div>
                <div className="text-[11px] text-slate-500 mt-0.5">{m.sub}</div>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* ── Main grid: charts + side panel ─────────────────────────────── */}
      <div className="grid grid-cols-1 xl:grid-cols-[1fr_500px] gap-5 items-start">
        <div className="space-y-5">
          {/* Charts card */}
          <div className="bg-white rounded-xl border border-slate-200 p-5">
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
              <KeyActionVerticalBars />
              <CohortChart />
            </div>
          </div>

          {/* Key Drivers — 3 cards, full width each */}
          <div className="bg-white rounded-xl border border-slate-200 p-5">
            <h3 className="text-base font-semibold text-slate-900">
              Key Drivers{" "}
              <span className="text-sm font-normal text-slate-500">
                (From Behavioral Analysis)
              </span>
            </h3>
            <p className="text-sm text-slate-500 mt-0.5">
              These behaviors show the strongest association with drop-off in
              the first 30 days.
            </p>

            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3 mt-4">
              {keyDrivers.map((d) => {
                const Icon = d.icon;
                return (
                  <div
                    key={d.n}
                    className="border border-slate-200 rounded-lg p-4"
                  >
                    <div className="flex items-start gap-3">
                      <div className="relative shrink-0">
                        <div
                          className={`h-10 w-10 rounded-full ${d.iconBg} flex items-center justify-center`}
                        >
                          <Icon size={18} className={d.iconColor} />
                        </div>
                        <div className="absolute -top-1 -right-1 h-5 w-5 rounded-full bg-emerald-500 text-white text-[11px] font-semibold flex items-center justify-center">
                          {d.n}
                        </div>
                      </div>
                      <div className="flex-1 min-w-0">
                        <div className="text-sm font-medium text-slate-800 leading-snug">
                          {d.title}
                        </div>
                        <div className="text-sm font-semibold text-red-600 mt-1.5">
                          {d.risk}
                        </div>
                        <div className="text-xs text-slate-500 mt-0.5">
                          {d.sub}
                        </div>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          {/* Segment Context */}
          <div className="bg-white rounded-xl border border-slate-200 p-5">
            <h3 className="text-base font-semibold text-slate-900">
              Primary Clusters (Drop-off Segments)
            </h3>
            <p className="text-sm text-slate-500 mt-0.5">
              This insight is most pronounced in the following segments.
            </p>

            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-3 mt-5">
              {segments.map((s) => {
                const Icon = s.icon;
                return (
                  <div
                    key={s.label}
                    className="border border-slate-200 rounded-lg p-3.5 flex items-start gap-3"
                  >
                    <div
                      className={`h-10 w-10 rounded-full ${s.iconBg} flex items-center justify-center shrink-0`}
                    >
                      <Icon size={16} className={s.iconColor} />
                    </div>
                    <div className="flex-1 min-w-0">
                      <div className="text-sm font-medium text-slate-800 leading-tight">
                        {s.label}
                      </div>
                      <div className="text-[11px] text-slate-500 mt-0.5">
                        {s.metric}
                      </div>
                      <div className="text-base font-semibold text-slate-900 tabular-nums mt-1">
                        {s.value}
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </div>

        {/* Right column */}
        <div className="space-y-4 xl:sticky xl:top-4">
          <ModelValidationCard />
          <RecommendedActionsCard />
        </div>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Charts — viewBox sized to match real rendered width
// ─────────────────────────────────────────────────────────────────────────────

const KeyActionVerticalBars: React.FC = () => {
  // viewBox now matches a more realistic rendered width so text reads at a sane size
  const W = 480;
  const H = 360;
  const pad = { l: 50, r: 20, t: 50, b: 70 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;
  const barWidth = 90;
  const gap = (innerW - barWidth * 2) / 3;
  const ys = (v: number) => pad.t + ((100 - v) / 100) * innerH;

  return (
    <div>
      <div className="flex items-center gap-1.5 mb-3">
        <h4 className="text-sm font-semibold text-slate-900">
          Drop-off Rate by Performed Key Action in First 3 Sessions
        </h4>
        <Info size={12} className="text-slate-400" />
      </div>

      <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-auto">
        {[0, 20, 40, 60, 80, 100].map((v) => (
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
              fontSize="13"
              fill="#94a3b8"
            >
              {v}%
            </text>
          </g>
        ))}

        {keyActionBars.map((b, i) => {
          const x = pad.l + gap * (i + 1) + barWidth * i;
          const y = ys(b.pct);
          const h = pad.t + innerH - y;
          return (
            <g key={b.label}>
              <rect
                x={x}
                y={y}
                width={barWidth}
                height={h}
                fill={b.color}
                rx="4"
              />
              <text
                x={x + barWidth / 2}
                y={y - 12}
                textAnchor="middle"
                fontSize="20"
                fontWeight="700"
                fill="#0f172a"
              >
                {b.pct}%
              </text>
              <text
                x={x + barWidth / 2}
                y={H - 38}
                textAnchor="middle"
                fontSize="14"
                fontWeight="500"
                fill="#475569"
              >
                {b.label}
              </text>
              <text
                x={x + barWidth / 2}
                y={H - 18}
                textAnchor="middle"
                fontSize="12"
                fill="#94a3b8"
              >
                (n = {b.n.toLocaleString()})
              </text>
            </g>
          );
        })}
      </svg>

      <div className="mt-3 px-3 py-2.5 bg-amber-50 border border-amber-100 rounded-md text-sm text-slate-700">
        Users without early action are{" "}
        <span className="font-semibold">3.2x more likely</span> to drop off.
      </div>
    </div>
  );
};

const CohortChart: React.FC = () => {
  const W = 480;
  const H = 360;
  const pad = { l: 50, r: 20, t: 30, b: 60 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;

  const xs = (i: number) =>
    pad.l + (i / Math.max(1, cohortSeries.length - 1)) * innerW;
  const ys = (v: number) => pad.t + ((100 - v) / 100) * innerH;

  const buildPath = (key: "noAction" | "withAction") =>
    cohortSeries
      .map((p, i) => `${i === 0 ? "M" : "L"} ${xs(i)} ${ys(p[key])}`)
      .join(" ");

  return (
    <div>
      <div className="flex items-center gap-1.5 mb-3">
        <h4 className="text-sm font-semibold text-slate-900">
          Drop-off Rate Over Time
        </h4>
        <Info size={12} className="text-slate-400" />
      </div>
      <div className="flex items-center gap-4 text-xs text-slate-600 mb-3">
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-red-500" /> No Key Action
          (n=8,946)
        </span>
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-emerald-500" /> Key Action
          Performed (n=6,344)
        </span>
      </div>

      <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-auto">
        {[0, 20, 40, 60, 80, 100].map((v) => (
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
              fontSize="13"
              fill="#94a3b8"
            >
              {v}%
            </text>
          </g>
        ))}

        <path
          d={buildPath("noAction")}
          fill="none"
          stroke="#ef4444"
          strokeWidth="2.5"
        />
        <path
          d={buildPath("withAction")}
          fill="none"
          stroke="#10b981"
          strokeWidth="2.5"
        />

        {cohortSeries.map((p, i) => {
          const isFirst = i === 0;
          const isLast = i === cohortSeries.length - 1;
          // Anchor first label "start" so it grows right; last "end" so it grows left;
          // everything in the middle stays "middle" centered on the dot.
          const anchor = isFirst ? "start" : isLast ? "end" : "middle";
          // Nudge the x position slightly off the dot so text doesn't sit on top of it
          const labelX = isFirst ? xs(i) + 8 : isLast ? xs(i) - 8 : xs(i);

          return (
            <g key={p.day}>
              <circle cx={xs(i)} cy={ys(p.noAction)} r="4" fill="#ef4444" />
              <circle cx={xs(i)} cy={ys(p.withAction)} r="4" fill="#10b981" />
              <text
                x={labelX}
                y={ys(p.noAction) - 10}
                textAnchor={anchor}
                fontSize="13"
                fontWeight="500"
                fill="#475569"
              >
                {p.noAction.toFixed(1)}%
              </text>
              <text
                x={labelX}
                y={ys(p.withAction) + 18}
                textAnchor={anchor}
                fontSize="13"
                fontWeight="500"
                fill="#475569"
              >
                {p.withAction.toFixed(1)}%
              </text>
              {/* X-axis day label stays centered — no overlap risk */}
              <text
                x={xs(i)}
                y={H - 28}
                textAnchor="middle"
                fontSize="13"
                fill="#94a3b8"
              >
                {p.day}
              </text>
            </g>
          );
        })}
        <text
          x={W / 2}
          y={H - 6}
          textAnchor="middle"
          fontSize="13"
          fontWeight="500"
          fill="#64748b"
        >
          Days Since First Session
        </text>
      </svg>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Right-column cards — unchanged
// ─────────────────────────────────────────────────────────────────────────────

const ModelValidationCard: React.FC = () => {
  const navigate = useNavigate();
  return (
    <div className="bg-white rounded-xl border border-slate-200 p-4">
      <div className="flex items-start gap-2.5">
        <div className="h-9 w-9 rounded-lg bg-emerald-50 flex items-center justify-center shrink-0">
          <ShieldCheck size={16} className="text-emerald-600" />
        </div>
        <div className="flex-1">
          <h4 className="text-sm font-semibold text-slate-900">
            Model Validation{" "}
            <span className="text-xs font-normal text-slate-500">
              (Drop-off Risk Model)
            </span>
          </h4>
        </div>
      </div>

      <p className="text-sm text-slate-600 mt-3">
        Our LightGBM model independently confirms that early inaction is one of
        the strongest predictors of drop-off.
      </p>

      <div className="grid grid-cols-2 gap-3 mt-4">
        <div>
          <div className="text-[11px] text-slate-500">Model</div>
          <div className="text-lg font-semibold text-slate-900 mt-0.5">
            Drop-off Risk Model
          </div>
          <div className="text-[10px] text-slate-500">
            Binary Classification
          </div>

          <div className="text-[11px] text-slate-500 mt-3">Algorithm</div>
          <div className="text-lg font-semibold text-slate-900 mt-0.5">
            LightGBM
          </div>

          <div className="text-[11px] text-slate-500 mt-3">Model Type</div>
          <div className="text-lg font-semibold text-slate-900 mt-0.5">
            Binary Classification
          </div>

          <div className="text-[11px] text-slate-500 mt-3">Objective</div>
          <div className="text-lg font-semibold text-slate-900 mt-0.5">
            Predict drop-off within 30 days
          </div>
        </div>
        <div className="space-y-3">
          <MetricPill label="AUC" value="0.81" caption="Good" />
          <MetricPill label="Precision" value="0.76" />
          <MetricPill label="Recall" value="0.72" />
        </div>
      </div>

      <div className="mt-4">
        <div className="text-[11px] font-medium text-slate-700 mb-1.5">
          Top Driver from Model (Global SHAP)
        </div>
        <div className="text-xs text-slate-600 mb-1.5">
          No key action in first 3 sessions
        </div>
        <div className="flex items-center gap-2">
          <div className="flex-1 h-1.5 bg-slate-100 rounded-full overflow-hidden">
            <div
              className="h-full bg-emerald-500 rounded-full"
              style={{ width: "72%" }}
            />
          </div>
          <span className="text-xs font-semibold text-slate-700 tabular-nums">
            0.29
          </span>
        </div>
      </div>

      <div className="flex gap-2 mt-4">
        <button
          className="flex-1 inline-flex items-center justify-center gap-1.5 px-3 py-2 rounded-lg border border-slate-200 text-xs font-medium text-blue-600 hover:bg-slate-50"
          onClick={() => navigate(`/model-risk`)}
        >
          View Model <ArrowRight size={12} />
        </button>
        <button
          className="flex-1 inline-flex items-center justify-center gap-1.5 px-3 py-2 rounded-lg border border-slate-200 text-xs font-medium text-blue-600 hover:bg-slate-50"
          onClick={() => navigate(`/users`)}
        >
          View High Risk Users <ArrowRight size={12} />
        </button>
      </div>
    </div>
  );
};

const MetricPill: React.FC<{
  label: string;
  value: string;
  caption?: string;
}> = ({ label, value, caption }) => (
  <div className="bg-slate-50 rounded-lg px-3 py-2">
    <div className="text-[10px] text-slate-500 uppercase tracking-wide">
      {label}
    </div>
    <div className="flex items-baseline gap-1.5 mt-0.5">
      <span className="text-lg font-semibold text-slate-900 tabular-nums">
        {value}
      </span>
      {caption && (
        <span className="text-[10px] font-medium text-emerald-600">
          {caption}
        </span>
      )}
    </div>
  </div>
);

function RecommendedActionsCard() {
  return (
    <div className="bg-white rounded-xl border border-slate-200 p-4">
      <h4 className="text-lg font-semibold text-slate-900">
        Recommended Actions
      </h4>
      <p className="text-[14px] text-slate-500 mt-0.5">
        Actions you can take now to reduce drop-off.
      </p>

      <div className="mt-3 space-y-2">
        {recommendedActions.map((a) => {
          const Icon = a.icon;
          return (
            <div
              key={a.title}
              className="flex items-start gap-2.5 p-2.5 rounded-lg hover:bg-slate-50 cursor-pointer transition-colors"
            >
              <div className="h-7 w-7 rounded-lg bg-slate-100 flex items-center justify-center shrink-0">
                <Icon size={13} className="text-slate-600" />
              </div>
              <div className="flex-1 min-w-0">
                <div className="text-lg font-medium text-slate-800">
                  {a.title}
                </div>
                <div className="text-[14px] text-slate-500 mt-0.5">{a.sub}</div>
              </div>
              <ChevronRight
                size={13}
                className="text-slate-400 mt-1 shrink-0"
              />
            </div>
          );
        })}
      </div>

      <button className="w-full mt-3 inline-flex items-center justify-center gap-1.5 px-3 py-2.5 rounded-lg bg-emerald-500 text-white text-xs font-semibold hover:bg-emerald-600">
        Create Intervention Campaign <ArrowRight size={12} />
      </button>
      <button className="w-full mt-2 text-xs text-slate-500 hover:text-slate-700">
        View A/B Test Ideas
      </button>
    </div>
  );
}

export default InsightDetailPage;
