import React from "react";
import {
  TrendingDown,
  AlertTriangle,
  Users,
  ChevronRight,
  Loader2,
  AlertCircle,
  Mail,
  Phone,
  XCircle,
} from "lucide-react";
import { useDropoffData } from "@/hooks/useDropoffData";
import { useNavigate } from "react-router-dom";
import { TrendingUp } from "lucide-react";

const severityColor: Record<string, string> = {
  high: "bg-red-100 text-red-700 border-red-200",
  medium: "bg-amber-100 text-amber-700 border-amber-200",
  low: "bg-slate-100 text-slate-700 border-slate-200",
};

// ─────────────────────────────────────────────────────────────────────────────
// MOCK DATA — replace with real fields from useDropoffData() once available.
// Suggested DB columns: dropoff_daily(day, rate_pct), dropoff_by_channel(name,
// rate_pct, color), dropoff_outcomes(label, users, pct, within_days, icon).
// ─────────────────────────────────────────────────────────────────────────────
const overTime = [
  { day: "Apr 22", val: 60.1 },
  { day: "Apr 23", val: 59.2 },
  { day: "Apr 24", val: 61.3 },
  { day: "Apr 25", val: 63.5 },
  { day: "Apr 26", val: 62.0 },
  { day: "Apr 27", val: 61.0 },
  { day: "Apr 28", val: 62.4 },
];

const channels = [
  { label: "Android App", value: 40.6, color: "#10b981" },
  { label: "IOS App", value: 59.4, color: "#3b82f6" }
];

const outcomes = [
  {
    icon: Mail,
    iconBg: "bg-emerald-500",
    label: "Returned & Completed Later",
    users: 8342,
    pct: 44.1,
    within: "Within 7 days",
  },
  {
    icon: Phone,
    iconBg: "bg-blue-500",
    label: "Switched to Phone / Other Channel",
    users: 5845,
    pct: 31.3,
    within: "Within 7 days",
  },
  {
    icon: XCircle,
    iconBg: "bg-violet-500",
    label: "No Further Activity",
    users: 1103,
    pct: 24.6,
    within: "Within 7 days",
  },
];

const droppedAt = [
  { label: "Key Action Screen", pct: 34, color: "#10b981" },
  { label: "Form / Input", pct: 38, color: "#3b82f6" },
  { label: "Other", pct: 28, color: "#8b5cf6" },
];

const TOTAL_DROPPED = 15290;
// ─────────────────────────────────────────────────────────────────────────────

const DropoffPage: React.FC = () => {
  const { steps, screens, metrics, loading, error } = useDropoffData();
  const navigate = useNavigate();

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <Loader2 className="h-6 w-6 animate-spin text-slate-500" />
      </div>
    );
  }

  if (error) {
    return (
      <div className="bg-red-50 border border-red-200 rounded-xl p-5 flex items-start gap-3">
        <AlertCircle className="text-red-500 mt-0.5" size={16} />
        <div>
          <div className="text-sm font-semibold text-red-700">
            Unable to load drop-off data
          </div>
          <div className="text-xs text-red-600 mt-0.5">{error}</div>
        </div>
      </div>
    );
  }

  if (!steps.length) {
    return (
      <div className="bg-white border border-slate-200 rounded-xl p-8 text-center">
        <TrendingDown className="mx-auto text-slate-400 mb-2" size={24} />
        <div className="text-sm font-medium text-slate-700">
          No drop-off data available
        </div>
      </div>
    );
  }

  const maxUsers = Math.max(...steps.map((s) => s.users));

  return (
    <div className="space-y-5">
      {/* ── Top metric cards (unchanged) ─────────────────────────────────── */}
      <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-4">
        {/* ── First Widget ─────────────────────────────────── */}
        <div className="bg-white rounded-xl border border-slate-200 p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-500">
              Overall Drop-off
            </span>
            <TrendingDown size={14} className="text-red-500" />
          </div>
          <div className="text-2xl font-semibold text-green-900 mt-1.5">
            {metrics.overallDropPct}%
          </div>
          <div className="text-[11px] text-slate-500 mt-1">
            From first to last step
          </div>
        </div>
        {/* ── Second Widget ─────────────────────────────────── */}
        <div className="bg-white rounded-xl border border-slate-200 p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-500">
              Users Lost
            </span>
            <Users size={14} className="text-slate-400" />
          </div>
          <div className="text-2xl font-semibold text-green-900 mt-1.5">
            {metrics.usersLost.toLocaleString()}
          </div>
          <div className="text-[11px] text-slate-500 mt-1">
            Across full funnel
          </div>
        </div>

        <div className="bg-white rounded-xl border border-slate-200 p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-500">
              Critical Screens
            </span>
            <AlertTriangle size={14} className="text-amber-500" />
          </div>
          <div className="text-2xl font-semibold text-green-900 mt-1.5">
            {metrics.criticalScreens}
          </div>
          <div className="text-[11px] text-slate-500 mt-1">
            Require immediate review
          </div>
        </div>
        <div className="bg-white rounded-xl border border-slate-200 p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-500">
              Biggest Step Drop
            </span>
            <TrendingDown size={14} className="text-slate-400" />
          </div>
          <div className="text-2xl font-semibold text-green-900 mt-1.5">
            {metrics.biggestStep ? `${metrics.biggestStep.pct}%` : "—"}
          </div>
          <div className="text-[11px] text-slate-500 mt-1 truncate">
            {metrics.biggestStep
              ? `${metrics.biggestStep.from} → ${metrics.biggestStep.to}`
              : "No data"}
          </div>
        </div>
        {/* ── Third Widget (NEW) ─────────────────────────────────── */}
        <div className="bg-white rounded-xl border border-slate-200 p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-500">
              Return Rate (7 Days)
            </span>
            <TrendingUp size={14} className="text-slate-400" />
          </div>
          <div className="text-2xl font-semibold text-green-900 mt-1.5">
            61.3%
          </div>
          <div className="text-[11px] text-red-600 mt-1 flex items-center gap-1">
            <span>▲</span>
            <span className="font-medium">3.1pp</span>
            <span className="text-slate-500 font-normal">
              vs Apr 15 – Apr 21
            </span>
          </div>
        </div>

        <div className="bg-white rounded-xl border border-slate-200 p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-500">
              Returners (7 Days)
            </span>
            <Users size={14} className="text-slate-400" />
          </div>
          <div className="text-2xl font-semibold text-green-900 mt-1.5">
            9366
          </div>
          <div className="text-[11px] text-slate-500 mt-1">
            Of dropped off users
          </div>
        </div>
      </div>

      {/* ── Funnel + Over-Time + Channel + Insights ──────────────────────── */}
      <div className="grid grid-cols-1 xl:grid-cols-3 gap-5">
        {/* Funnel — unchanged */}
        <div className="bg-white rounded-xl border border-slate-200 p-5">
          <h3 className="text-base font-semibold text-green-900">
            Drop-off Funnel
          </h3>
          <p className="text-xs text-slate-500 mt-0.5">
            Conversion funnel by step
          </p>

          <div className="mt-5 space-y-3">
            {steps.map((s, i) => {
              const width = (s.users / maxUsers) * 100;
              return (
                <div key={s.id}>
                  <div className="flex items-center justify-between text-xs mb-1">
                    <div className="flex items-center gap-2 text-slate-700 font-medium">
                      <span className="h-5 w-5 rounded bg-slate-100 text-slate-600 flex items-center justify-center text-[10px] font-semibold">
                        {i + 1}
                      </span>
                      {s.step_name}
                    </div>
                    <div className="flex items-center gap-3 tabular-nums">
                      <span className="text-slate-800 font-semibold">
                        {s.users.toLocaleString()}
                      </span>
                      {i > 0 && (
                        <span className="text-red-600 text-[11px] font-medium w-14 text-right">
                          -{s.dropoff_pct}%
                        </span>
                      )}
                    </div>
                  </div>
                  <div className="h-7 w-full bg-slate-100 rounded-md overflow-hidden">
                    <div
                      className="h-full bg-gradient-to-r from-emerald-500 to-emerald-400 rounded-md flex items-center px-2 text-[10px] font-semibold text-white"
                      style={{ width: `${width}%` }}
                    >
                      {width > 12 &&
                        `${((s.users / steps[0].users) * 100).toFixed(1)}%`}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </div>

        {/* NEW: Drop-Off Rate Over Time + Drop-Off Rate by Channel stacked */}
        <div className="space-y-5">
          <DropoffOverTime data={overTime} />
          <DropoffByChannel data={channels} />
        </div>

        {/* Insights — unchanged */}
        <div className="bg-white rounded-xl border border-slate-200 p-5">
          <h3 className="text-base font-semibold text-green-900">
            Top 5 AI Insights
          </h3>
          <div className="mt-4 space-y-2">
            {screens.map((d) => (
              <div
                key={d.id}
                className="border border-slate-200 rounded-lg p-3 hover:bg-slate-50 transition-colors cursor-pointer"
                onClick={() => navigate("/insight")}
              >
                <div className="flex items-start justify-between gap-2">
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="text-sm font-medium text-slate-800">
                        {d.screen_name}
                      </span>
                      <span
                        className={`text-[10px] font-semibold uppercase tracking-wide px-1.5 py-0.5 rounded border ${severityColor[d.severity]}`}
                      >
                        {d.severity}
                      </span>
                    </div>
                    {d.reason && (
                      <p className="text-xs text-slate-500 mt-1">{d.reason}</p>
                    )}
                  </div>
                  <ChevronRight
                    size={14}
                    className="text-slate-400 mt-0.5 shrink-0"
                  />
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* ── NEW: What Happens After Drop-Off? ────────────────────────────── */}
      <WhatHappensAfter
        total={TOTAL_DROPPED}
        outcomes={outcomes}
        droppedAt={droppedAt}
      />
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Sub-components
// ─────────────────────────────────────────────────────────────────────────────

const DropoffOverTime: React.FC<{ data: { day: string; val: number }[] }> = ({
  data,
}) => {
  const W = 500;
  const H = 200;
  const pad = { l: 36, r: 12, t: 16, b: 26 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;

  const minV = 40;
  const maxV = 70;
  const xs = (i: number) => pad.l + (i / Math.max(1, data.length - 1)) * innerW;
  const ys = (v: number) => pad.t + ((maxV - v) / (maxV - minV)) * innerH;

  const path = data
    .map((p, i) => `${i === 0 ? "M" : "L"} ${xs(i)} ${ys(p.val)}`)
    .join(" ");

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-4">
      <h3 className="text-sm font-semibold text-green-900">
        Drop-Off Rate Over Time{" "}
        <span className="text-slate-400 font-normal">(Last 7 Days)</span>
      </h3>
      <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-[200px] mt-2">
        {[40, 50, 60, 70].map((v) => (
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
              {v}%
            </text>
          </g>
        ))}
        <path
          d={path}
          fill="none"
          stroke="#10b981"
          strokeWidth="2"
          strokeLinejoin="round"
        />
        {data.map((p, i) => (
          <g key={p.day}>
            <circle cx={xs(i)} cy={ys(p.val)} r="3" fill="#10b981" />
            <text
              x={xs(i)}
              y={ys(p.val) - 8}
              textAnchor="middle"
              fontSize="9"
              fill="#475569"
            >
              {p.val.toFixed(1)}%
            </text>
            <text
              x={xs(i)}
              y={H - 8}
              textAnchor="middle"
              fontSize="9"
              fill="#94a3b8"
            >
              {p.day}
            </text>
          </g>
        ))}
      </svg>
    </div>
  );
};

const DropoffByChannel: React.FC<{
  data: { label: string; value: number; color: string }[];
}> = ({ data }) => {
  // Donut driven by relative weighting of the rates (visualization only).
  const total = data.reduce((s, d) => s + d.value, 0) || 1;
  const C = 2 * Math.PI * 50;
  let offset = 0;

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-4">
      <h3 className="text-sm font-semibold text-green-900 mb-3">
        Drop-Off Rate by Channel
      </h3>
      <div className="flex items-center gap-4">
        <svg
          viewBox="0 0 140 140"
          className="h-[140px] w-[140px] shrink-0 -rotate-90"
        >
          <circle
            cx="70"
            cy="70"
            r="50"
            fill="none"
            stroke="#f1f5f9"
            strokeWidth="18"
          />
          {data.map((d) => {
            const len = (d.value / total) * C;
            const seg = (
              <circle
                key={d.label}
                cx="70"
                cy="70"
                r="50"
                fill="none"
                stroke={d.color}
                strokeWidth="18"
                strokeDasharray={`${len} ${C - len}`}
                strokeDashoffset={-offset}
              />
            );
            offset += len;
            return seg;
          })}
        </svg>
        <div className="flex-1 space-y-2 text-xs">
          {data.map((d) => (
            <div
              key={d.label}
              className="flex items-center justify-between gap-2"
            >
              <span className="flex items-center gap-2 text-slate-600">
                <span
                  className="h-2 w-2 rounded-full"
                  style={{ backgroundColor: d.color }}
                />
                {d.label}
              </span>
              <span className="text-green-900 font-medium tabular-nums">
                {d.value.toFixed(1)}%
              </span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

const WhatHappensAfter: React.FC<{
  total: number;
  outcomes: typeof outcomes;
  droppedAt: typeof droppedAt;
}> = ({ total, outcomes, droppedAt }) => {
  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-base font-semibold text-green-900">
        What Happens After Drop-Off?
      </h3>
      <p className="text-xs text-slate-500 mt-0.5">
        {total.toLocaleString()} users dropped off in this period
      </p>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 mt-5">
        {/* Outcomes */}
        <div className="flex flex-wrap gap-6">
          {outcomes.map((o) => {
            const Icon = o.icon;
            return (
              <div
                key={o.label}
                className="flex items-center gap-3 min-w-[180px]"
              >
                <div
                  className={`h-12 w-12 rounded-full ${o.iconBg} flex items-center justify-center shrink-0`}
                >
                  <Icon size={20} className="text-white" />
                </div>
                <div>
                  <div className="flex items-baseline gap-1.5">
                    <span className="text-xl font-semibold text-green-900 tabular-nums">
                      {o.users.toLocaleString()}
                    </span>
                    <span className="text-xs text-slate-500 tabular-nums">
                      ({o.pct.toFixed(1)}%)
                    </span>
                  </div>
                  <div className="text-[11px] text-slate-700 font-medium">
                    {o.label}
                  </div>
                  <div className="text-[10px] text-slate-400">{o.within}</div>
                </div>
              </div>
            );
          })}
        </div>

        {/* Stacked bar — where they dropped off */}
        <div>
          <div className="text-xs font-medium text-slate-700 mb-3">
            These users dropped off at:
          </div>
          <div className="flex h-7 w-full rounded-md overflow-hidden">
            {droppedAt.map((d) => (
              <div
                key={d.label}
                className="flex items-center justify-center text-[10px] font-semibold text-white"
                style={{ width: `${d.pct}%`, backgroundColor: d.color }}
                title={`${d.label}: ${d.pct}%`}
              >
                {d.pct}%
              </div>
            ))}
          </div>
          <div className="flex flex-wrap gap-x-4 gap-y-1.5 mt-3 text-[11px] text-slate-600">
            {droppedAt.map((d) => (
              <span key={d.label} className="flex items-center gap-1.5">
                <span
                  className="h-2 w-2 rounded-full"
                  style={{ backgroundColor: d.color }}
                />
                {d.label}
              </span>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
};

export default DropoffPage;
