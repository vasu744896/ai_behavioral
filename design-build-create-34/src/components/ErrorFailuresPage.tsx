import React, { useState } from "react";
import RegionMap from "./RegionMap";
import { format } from "date-fns";
import { useNavigate } from "react-router-dom";

import {
  AlertTriangle,
  ServerCrash,
  Clock,
  Users,
  Activity,
  Info,
  ArrowUp,
  ArrowDown,
  Loader2,
  AlertCircle,
  Zap,
  ChevronRight,
  Sparkles,
  Lightbulb,
  TrendingUp,
  Target,
  Wrench,
  Globe,
  RotateCw,
} from "lucide-react";
import { useErrorEvents, AggregatedMetrics } from "@/hooks/useErrorEvents";
import { supabase } from "@/lib/supabase";
import { useToast } from "@/hooks/use-toast";

const formatNum = (n: number) => n.toLocaleString();
const deviceColors: Record<string, string> = {
  "iOS App": "#8b5cf6",
  "Android App": "#10b981",
  "Web (Browser)": "#f97316",
  "iPad App": "#3b82f6",
  Other: "#94a3b8",
};
const getDeviceColor = (label: string) => deviceColors[label] ?? "#94a3b8";

// ─────────────────────────────────────────────────────────────────────────────
// Key Insights data
// ─────────────────────────────────────────────────────────────────────────────

type Severity = "HIGH" | "MEDIUM" | "LOW";

interface InsightItem {
  title: string;
  description: string;
  severity: Severity;
  relatedTag?: string; // for "Related Insight (from Drop-Off Analysis)" etc.
}

const keyInsights: InsightItem[] = [
  {
    title: "Errors in Booking Flows Reduce Completion",
    description:
      "Users encountering errors during booking are 2.2x more likely to abandon the process.",
    severity: "HIGH",
  },
  {
    title: "A Small Number of Errors Drive Most Impact",
    description:
      "The top 3 error types account for over 60% of affected users.",
    severity: "HIGH",
  },
  {
    title: "Repeated Errors Increase Abandonment Risk",
    description:
      "Users experiencing multiple errors in a session are 2.3x more likely to abandon their journey.",
    severity: "MEDIUM",
  },
  {
    title: "Error Impact Is Concentrated in Specific Segments",
    description:
      "Error rates are up to 1.8x higher for certain regions and devices.",
    severity: "MEDIUM",
  },
  {
    title: "Error Rates Increase During Peak Usage",
    description: "Error rates increase by ~25% during peak usage periods.",
    severity: "LOW",
  },
  {
    title: "Technical Errors Increase Abandonment Risk",
    description:
      "Users experiencing repeated API errors or slow responses are over 2.5x more likely to abandon.",
    severity: "MEDIUM",
    relatedTag: "Related Insight (from Drop-Off Analysis)",
  },
];

interface ActionItem {
  title: string;
  description: string;
  severity: Severity;
  icon: React.ComponentType<{ size?: number; className?: string }>;
}

const recommendedActions: ActionItem[] = [
  {
    title: "Prioritise High-Impact Errors",
    description:
      "Focus engineering effort on resolving the top error types affecting the largest number of patients.",
    severity: "HIGH",
    icon: Target,
  },
  {
    title: "Investigate Booking Flow Issues",
    description:
      "Review booking journeys with elevated error rates to reduce abandonment and improve completion.",
    severity: "HIGH",
    icon: Wrench,
  },
  {
    title: "Address Segment-Specific Issues",
    description:
      "Target fixes for regions and devices with higher error rates to improve patient experience.",
    severity: "MEDIUM",
    icon: Globe,
  },
  {
    title: "Monitor Peak Usage Performance",
    description:
      "Assess system performance during high-traffic periods to prevent error spikes.",
    severity: "LOW",
    icon: Activity,
  },
  {
    title: "Support Post-Fix Re-Engagement",
    description:
      "Once issues are resolved, re-engage affected users to encourage completion of key actions.",
    severity: "MEDIUM",
    icon: RotateCw,
  },
];

// Severity → badge style
const severityStyles: Record<Severity, { bg: string; text: string }> = {
  HIGH: { bg: "bg-rose-50", text: "text-rose-600" },
  MEDIUM: { bg: "bg-amber-50", text: "text-amber-700" },
  LOW: { bg: "bg-slate-100", text: "text-slate-600" },
};

const SeverityBadge: React.FC<{ severity: Severity }> = ({ severity }) => {
  const s = severityStyles[severity];
  return (
    <span
      className={`inline-flex items-center px-2 py-0.5 rounded text-[10px] font-semibold uppercase tracking-wide ${s.bg} ${s.text}`}
    >
      {severity}
    </span>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Key Insights Panel
// ─────────────────────────────────────────────────────────────────────────────

const KeyInsightsPanel: React.FC = () => {
  const navigate = useNavigate();
  const isLastElement = keyInsights.length - 1;

  return (
    <div className="bg-white border border-slate-200 rounded-xl p-5 h-full">
      <div className="flex items-center gap-2 mb-4">
        <div className="h-9 w-9 rounded-lg bg-violet-50 flex items-center justify-center">
          <Lightbulb size={18} className="text-violet-500" />
        </div>
        <div>
          <h2 className="text-base font-semibold text-slate-900">
            Key Insights
          </h2>
          <p className="text-xs text-slate-500 mt-0.5">
            AI-detected patterns from error telemetry
          </p>
        </div>
      </div>

      <div className="space-y-2.5">
        {keyInsights.map((insight, i) => (
          <div
            key={i}
            className={`border border-slate-200 rounded-lg p-3.5 hover:border-slate-300 hover:bg-slate-50/50 transition-colors flex items-start gap-3 ${
              i === isLastElement ? "cursor-pointer" : ""
            }`}
            onClick={
              i === isLastElement ? () => navigate("/dropoff") : undefined
            }
          >
            <div className="flex-1 min-w-0">
              {insight.relatedTag && (
                <div className="text-[10px] font-medium text-slate-600 uppercase tracking-wide mb-1">
                  {insight.relatedTag}
                </div>
              )}
              <div className="flex items-center gap-2 flex-wrap">
                <span className="text-sm font-semibold text-slate-800">
                  {insight.title}
                </span>
                <SeverityBadge severity={insight.severity} />
              </div>
              <p className="text-xs text-slate-600 mt-1 leading-relaxed">
                {insight.description}
              </p>
            </div>
            <ChevronRight size={16} className="text-slate-400 shrink-0 mt-1" />
          </div>
        ))}
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Recommended Actions Panel
// ─────────────────────────────────────────────────────────────────────────────

const RecommendedActionsPanel: React.FC = () => (
  <div className="bg-white border border-slate-200 rounded-xl p-5 h-full">
    <div className="flex items-center gap-2 mb-4">
      <div className="h-9 w-9 rounded-lg bg-emerald-50 flex items-center justify-center">
        <Sparkles size={18} className="text-emerald-500" />
      </div>
      <div>
        <h2 className="text-base font-semibold text-slate-900">
          Recommended Actions
        </h2>
        <p className="text-xs text-slate-500 mt-0.5">
          Suggested next steps to reduce error impact
        </p>
      </div>
    </div>

    <div className="space-y-2.5">
      {recommendedActions.map((action, i) => {
        const Icon = action.icon;
        return (
          <div
            key={i}
            className="border border-slate-200 rounded-lg p-3.5 hover:border-slate-300 hover:bg-slate-50/50 transition-colors flex items-start gap-3"
          >
            <div className="h-8 w-8 rounded-lg bg-slate-50 flex items-center justify-center shrink-0 mt-0.5">
              <Icon size={15} className="text-slate-500" />
            </div>
            <div className="flex-1 min-w-0">
              <div className="flex items-center gap-2 flex-wrap">
                <span className="text-sm font-semibold text-slate-800">
                  {action.title}
                </span>
                <SeverityBadge severity={action.severity} />
              </div>
              <p className="text-xs text-slate-600 mt-1 leading-relaxed">
                {action.description}
              </p>
            </div>
            <ChevronRight size={16} className="text-slate-400 shrink-0 mt-1" />
          </div>
        );
      })}
    </div>
  </div>
);

// ---------- Metric Cards ----------
const ErrorMetrics: React.FC<{ metrics: AggregatedMetrics }> = ({
  metrics,
}) => {
  const cards = [
    {
      label: "Total Errors",
      value: formatNum(metrics.totalErrors),
      delta: "18.7%",
      icon: AlertTriangle,
      iconBg: "bg-red-50",
      iconColor: "text-red-500",
    },
    {
      label: "API Failures",
      value: formatNum(metrics.apiFailures),
      delta: "15.3%",
      icon: ServerCrash,
      iconBg: "bg-orange-50",
      iconColor: "text-orange-500",
    },
    {
      label: "Network Failures",
      value: formatNum(metrics.networkFailures),
      delta: "12.5%",
      icon: Zap,
      iconBg: "bg-amber-50",
      iconColor: "text-amber-500",
    },
    {
      label: "Authentication Failures",
      value: formatNum(metrics.authFailures),
      delta: "8.9%",
      icon: AlertCircle,
      iconBg: "bg-cyan-50",
      iconColor: "text-cyan-500",
    },
    {
      label: "Timeout Events",
      value: formatNum(metrics.timeoutEvents),
      delta: "22.1%",
      icon: Clock,
      iconBg: "bg-violet-50",
      iconColor: "text-violet-500",
    },
    {
      label: "Patients Affected",
      value: formatNum(metrics.patientsAffected),
      delta: "20.4%",
      icon: Users,
      iconBg: "bg-blue-50",
      iconColor: "text-blue-500",
    },
    {
      label: "Error Rate",
      value: `${metrics.errorRate.toFixed(2)}%`,
      delta: "0.38pp",
      icon: Activity,
      iconBg: "bg-emerald-50",
      iconColor: "text-emerald-500",
    },
  ];

  return (
    <div className="grid grid-cols-2 md:grid-cols-7 lg:grid-cols-7 gap-4">
      {cards.map((m) => {
        const Icon = m.icon;
        return (
          <div
            key={m.label}
            className="bg-white border border-slate-200 rounded-xl p-4"
          >
            <div className="flex items-start gap-3">
              <div
                className={`h-10 w-10 rounded-lg flex items-center justify-center ${m.iconBg}`}
              >
                <Icon size={18} className={m.iconColor} />
              </div>
              <div className="flex-1 min-w-0">
                <div className="text-xs text-slate-500">{m.label}</div>
                <div className="text-2xl font-semibold text-slate-900 mt-0.5">
                  {m.value}
                </div>
              </div>
            </div>
          </div>
        );
      })}
    </div>
  );
};

// ---------- Line Chart ----------
const EventsOverTime: React.FC<{ series: AggregatedMetrics["timeSeries"] }> = ({
  series,
}) => {
  const days = series.map((s) => s.day);
  const errors = series.map((s) => s.errors);
  const apis = series.map((s) => s.apis);
  const timeouts = series.map((s) => s.timeouts);
  const maxV = Math.max(1, ...errors, ...apis, ...timeouts);

  const W = 550;
  const H = 200;
  const pad = { l: 34, r: 12, t: 14, b: 26 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;

  const toCoords = (arr: number[]) =>
    arr.map((v, i) => {
      const x = pad.l + (i / Math.max(1, arr.length - 1)) * innerW;
      const y = pad.t + innerH - (v / maxV) * innerH;
      return [x, y] as [number, number];
    });

  const buildSmoothPath = (arr: number[]): string => {
    const pts = toCoords(arr);
    if (pts.length === 0) return "";
    if (pts.length === 1) return `M ${pts[0][0]},${pts[0][1]}`;
    const t = 0.2;
    let d = `M ${pts[0][0]},${pts[0][1]}`;
    for (let i = 0; i < pts.length - 1; i++) {
      const p0 = pts[i - 1] ?? pts[i];
      const p1 = pts[i];
      const p2 = pts[i + 1];
      const p3 = pts[i + 2] ?? p2;
      const cp1x = p1[0] + (p2[0] - p0[0]) * t;
      const cp1y = p1[1] + (p2[1] - p0[1]) * t;
      const cp2x = p2[0] - (p3[0] - p1[0]) * t;
      const cp2y = p2[1] - (p3[1] - p1[1]) * t;
      d += ` C ${cp1x},${cp1y} ${cp2x},${cp2y} ${p2[0]},${p2[1]}`;
    }
    return d;
  };

  const yTicks = 5;

  return (
    <div className="bg-white border border-slate-200 rounded-xl p-3 flex flex-col">
      <div className="flex items-center justify-between mb-2">
        <div className="flex items-center gap-1.5">
          <h3 className="text-sm font-semibold text-slate-900">
            Error, Failure &amp; Timeout Events Over Time
          </h3>
          <Info size={12} className="text-slate-400" />
        </div>
      </div>

      <div className="flex items-center gap-4 text-[11px] text-slate-400 mb-1">
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-red-500" /> Errors
        </span>
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-teal-500" /> API Failures
        </span>
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-violet-500" /> Timeout Events
        </span>
      </div>
      <svg
        viewBox={`0 0 ${W} ${H}`}
        preserveAspectRatio="none"
        className="w-full"
      >
        {Array.from({ length: yTicks }).map((_, i) => {
          const y = pad.t + innerH - (i / (yTicks - 1)) * innerH;
          const val = Math.round((maxV * i) / (yTicks - 1));
          return (
            <g key={i}>
              <line x1={pad.l} x2={W - pad.r} y1={y} y2={y} stroke="#f1f5f9" />
              <text
                x={pad.l - 6}
                y={y + 3}
                textAnchor="end"
                fontSize="9"
                fill="#94a3b8"
              >
                {val >= 1000 ? `${(val / 1000).toFixed(1)}K` : val}
              </text>
            </g>
          );
        })}

        <path
          fill="none"
          stroke="#ef4444"
          strokeWidth="3"
          strokeLinejoin="round"
          strokeLinecap="round"
          d={buildSmoothPath(errors)}
        />
        <path
          fill="none"
          stroke="#06b6d4"
          strokeWidth="3"
          strokeLinejoin="round"
          strokeLinecap="round"
          d={buildSmoothPath(apis)}
        />
        <path
          fill="none"
          stroke="#8b5cf6"
          strokeWidth="3"
          strokeLinejoin="round"
          strokeLinecap="round"
          d={buildSmoothPath(timeouts)}
        />

        {[errors, apis, timeouts].map((arr, si) => {
          const color = ["#ef4444", "#06b6d4", "#8b5cf6"][si];
          return arr.map((v, i) => {
            const x = pad.l + (i / Math.max(1, arr.length - 1)) * innerW;
            const y = pad.t + innerH - (v / maxV) * innerH;
            return (
              <circle key={`${si}-${i}`} cx={x} cy={y} r="2.5" fill={color} />
            );
          });
        })}

        {(() => {
          const maxLabels = Math.floor(innerW / 50);
          const stride = Math.max(1, Math.ceil(days.length / maxLabels));
          return days.map((d, i) => {
            const isFirst = i === 0;
            const isLast = i === days.length - 1;
            if (!isFirst && !isLast && i % stride !== 0) return null;
            const x = pad.l + (i / Math.max(1, days.length - 1)) * innerW;
            return (
              <text
                key={`${d}-${i}`}
                x={x}
                y={H - 8}
                textAnchor="middle"
                fontSize="9"
                fill="#94a3b8"
              >
                {d}
              </text>
            );
          });
        })()}
      </svg>
    </div>
  );
};

// ---------- Donut ----------
// ---------- Donut ----------
const DeviceDonut: React.FC<{
  data: AggregatedMetrics["byDevice"];
  total: number;
}> = ({ data, total }) => {
  // SVG arc-path-based donut. No strokeDasharray = no segment artifacts.
  const cx = 80;
  const cy = 80;
  const outerR = 70;
  const innerR = 50;

  // Convert a value-fraction (0..1) to {x, y} on a circle.
  // Starts at 12 o'clock and goes clockwise.
  const pointOnCircle = (fraction: number, radius: number) => {
    const angle = fraction * 2 * Math.PI - Math.PI / 2; // -π/2 = 12 o'clock
    return {
      x: cx + radius * Math.cos(angle),
      y: cy + radius * Math.sin(angle),
    };
  };

  // Build an annular sector (donut slice) as a single closed path
  const buildSlicePath = (startFrac: number, endFrac: number) => {
    const fraction = endFrac - startFrac;
    if (fraction <= 0) return "";

    // Full ring case (single segment = 100%)
    if (fraction >= 1) {
      return [
        `M ${cx} ${cy - outerR}`,
        `A ${outerR} ${outerR} 0 1 1 ${cx - 0.01} ${cy - outerR}`,
        `M ${cx} ${cy - innerR}`,
        `A ${innerR} ${innerR} 0 1 0 ${cx - 0.01} ${cy - innerR}`,
        `Z`,
      ].join(" ");
    }

    const largeArc = fraction > 0.5 ? 1 : 0;
    const outerStart = pointOnCircle(startFrac, outerR);
    const outerEnd = pointOnCircle(endFrac, outerR);
    const innerStart = pointOnCircle(endFrac, innerR);
    const innerEnd = pointOnCircle(startFrac, innerR);

    return [
      `M ${outerStart.x} ${outerStart.y}`,
      `A ${outerR} ${outerR} 0 ${largeArc} 1 ${outerEnd.x} ${outerEnd.y}`,
      `L ${innerStart.x} ${innerStart.y}`,
      `A ${innerR} ${innerR} 0 ${largeArc} 0 ${innerEnd.x} ${innerEnd.y}`,
      `Z`,
    ].join(" ");
  };

  // Accumulate fractions across segments
  let runningFrac = 0;
  const slices = data.map((d) => {
    const frac = total === 0 ? 0 : d.value / total;
    const start = runningFrac;
    const end = runningFrac + frac;
    runningFrac = end;
    return {
      ...d,
      path: buildSlicePath(start, end),
    };
  });

  return (
    <div className="bg-white border border-slate-200 rounded-xl p-4 flex flex-col">
      <h3 className="text-sm font-semibold text-slate-900 mb-3">
        Errors by Device
      </h3>

      <div className="flex items-center gap-4">
        {/* Donut — built from arc paths, not strokeDasharray */}
        <div className="relative w-[140px] h-[140px] shrink-0">
          <svg viewBox="0 0 160 160" className="h-full w-full">
            {/* Background ring fills gap if any segment renders sub-pixel */}
            <circle
              cx={cx}
              cy={cy}
              r={(outerR + innerR) / 2}
              fill="none"
              stroke="#f1f5f9"
              strokeWidth={outerR - innerR}
            />
            {slices.map((slice) => (
              <path
                key={slice.label}
                d={slice.path}
                fill={getDeviceColor(slice.label)}
                stroke="none"
              />
            ))}
          </svg>
          <div className="absolute inset-0 flex flex-col items-center justify-center pointer-events-none">
            <div className="text-lg font-bold text-slate-900 tabular-nums leading-none">
              {formatNum(total)}
            </div>
            <div className="text-[10px] text-slate-500 mt-0.5">Total</div>
          </div>
        </div>

        {/* Legend — compact, right-sized */}
        <div className="flex-1 min-w-0 full-h">
          {data.map((d) => (
            <div
              key={d.label}
              className="flex items-center justify-between gap-2"
            >
              <span className="flex items-center gap-1.5 text-slate-700 truncate">
                <span
                  className="h-2 w-2 rounded-full shrink-0"
                  style={{ backgroundColor: getDeviceColor(d.label) }}
                />
                <span className="truncate">{d.label}</span>
              </span>
              <span className="text-slate-900 font-semibold tabular-nums whitespace-nowrap">
                {formatNum(d.value)}
                <span className="text-slate-400 font-normal ml-1">
                  ({d.pct.toFixed(1)}%)
                </span>
              </span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

// ---------- KSA Heatmap ----------
const RegionHeatmap: React.FC<{ regions: AggregatedMetrics["byRegion"] }> = ({
  regions,
}) => {
  // Professional palette — matches deviceColors and dashboard accents elsewhere
  const REGION_COLORS = ["#8b5cf6", "#10b981", "#3b82f6"]; // blue, emerald, amber
  // #8b5cf6



  const deviceColors: Record<string, string> = {
  "iOS App": "#8b5cf6",
  "Android App": "#10b981",
  "Web (Browser)": "#f97316",
  "iPad App": "#3b82f6",
  Other: "#94a3b8",
};

  const getLevel = (rate: number) => (rate >= 2.0 ? "High" : "Medium");
  const getLevelColor = (rate: number) =>
    rate >= 2.0 ? "text-rose-600" : "text-amber-600";

  const groupRegion = (name: string) => {
    const normalized = name
      ?.trim()
      .toLowerCase()
      .replace(/\s*\([^)]*\)/g, "")
      .replace(/\//g, " ")
      .replace(/\s+/g, " ")
      .trim();
    if (!normalized) return undefined;

    if (normalized.includes("riyadh")) return "Central";
    if (
      ["jeddah", "madinah", "taif"].some((region) =>
        normalized.includes(region),
      )
    )
      return "Western";
    if (
      ["dammam", "al ahsa", "al-ahsa", "alahsa"].some((region) =>
        normalized.includes(region),
      )
    )
      return "Eastern";
    return undefined;
  };

  const groupedMap = new Map(
    ["Central", "Western", "Eastern"].map((name) => [
      name,
      { name, errors: 0, patients: 0, weightedRate: 0 },
    ]),
  );

  regions.forEach((region) => {
    const group = groupRegion(region.name);
    if (!group) return;
    const entry = groupedMap.get(group)!;
    entry.errors += region.errors;
    entry.patients += region.patients;
    entry.weightedRate += region.rate * region.errors;
  });

  const groupedRegions = Array.from(groupedMap.values()).map((region) => ({
    name: region.name,
    errors: region.errors,
    patients: region.patients,
    rate: region.errors ? region.weightedRate / region.errors : 0,
  }));

  return (
    <div className="bg-white border border-slate-200 rounded-xl p-4 flex flex-col">
      <div className="flex items-center gap-1.5 mb-3">
        <h3 className="text-sm font-semibold text-slate-900">
          Patients Affected by Region
        </h3>
        <Info size={30} className="text-slate-400" />
      </div>

      <div className="flex items-center gap-4">
        {/* Pie chart — fixed compact size */}
        <svg viewBox="0 0 160 160" className="w-[140px] h-[140px] shrink-0">
          {(() => {
            const pieData = groupedRegions;
            const total = pieData.reduce((sum, r) => sum + r.errors, 0) || 1;
            let startAngle = -Math.PI / 2; // start at top (12 o'clock)
            const cx = 80,
              cy = 80,
              r = 65;
            return pieData.map((region, i) => {
              const value = region.errors;
              const angle = (value / total) * 2 * Math.PI;
              const x1 = cx + r * Math.cos(startAngle);
              const y1 = cy + r * Math.sin(startAngle);
              const x2 = cx + r * Math.cos(startAngle + angle);
              const y2 = cy + r * Math.sin(startAngle + angle);
              const largeArc = angle > Math.PI ? 1 : 0;
              const pathData = [
                `M ${cx} ${cy}`,
                `L ${x1} ${y1}`,
                `A ${r} ${r} 0 ${largeArc} 1 ${x2} ${y2}`,
                "Z",
              ].join(" ");
              const midAngle = startAngle + angle / 2;
              const lx = cx + (r - 28) * Math.cos(midAngle);
              const ly = cy + (r - 28) * Math.sin(midAngle);
              const percent = ((value / total) * 100).toFixed(1);
              const el = (
                <g key={region.name}>
                  <path
                    d={pathData}
                    fill={REGION_COLORS[i % REGION_COLORS.length]}
                    stroke="#fff"
                    strokeWidth="2"
                  />
                  <text
                    x={lx}
                    y={ly - 4}
                    fontSize="10"
                    fontWeight="600"
                    fill="#ffffff"
                    textAnchor="middle"
                    alignmentBaseline="middle"
                  >
                    {region.name}
                  </text>
                  <text
                    x={lx}
                    y={ly + 8}
                    fontSize="9"
                    fontWeight="500"
                    fill="#ffffff"
                    textAnchor="middle"
                    alignmentBaseline="middle"
                  >
                    {percent}%
                  </text>
                </g>
              );
              startAngle += angle;
              return el;
            });
          })()}
        </svg>

        {/* Legend — compact, matches pie colors */}
        <div className="flex-1 min-w-0">
          {groupedRegions.map((r, idx) => (
            <div
              key={r.name}
              className="flex items-center justify-between gap-2"
            >
              <span className="flex items-center gap-1.5 text-slate-900 truncate">
                <span
                  className="h-2 w-2 rounded-full shrink-0"
                  style={{
                    backgroundColor: REGION_COLORS[idx % REGION_COLORS.length],
                  }}
                />
                <span className="truncate">{r.name}</span>
              </span>

            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

// ---------- Region Table ----------
const RegionTable: React.FC<{ regions: AggregatedMetrics["byRegion"] }> = ({
  regions,
}) => {
  const maxErrors = Math.max(1, ...regions.map((r) => r.errors));
  return (
    <div className="bg-white border border-slate-200 rounded-xl p-4 h-full flex flex-col">
      <div className="flex items-center gap-1.5 mb-3">
        <h3 className="text-sm font-semibold text-slate-900">
          Errors &amp; Patients Affected by Region
        </h3>
        <Info size={12} className="text-slate-400" />
      </div>
      <div className="overflow-x-auto">
        <table className="w-full text-xs">
          <thead>
            <tr className="text-slate-500 text-left">
              <th className="font-medium py-2 pr-3">Region</th>
              <th className="font-medium py-2 pr-3">Errors</th>
              <th className="font-medium py-2 pr-3">% of Total</th>
              <th className="font-medium py-2 pr-3">Patients Affected</th>
              <th className="font-medium py-2 pr-3">% of Total</th>
              <th className="font-medium py-2 pr-3">Error Rate</th>
              <th className="font-medium py-2 pr-3"></th>
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            {regions.map((r) => (
              <tr key={r.name} className="text-slate-700">
                <td className="py-2.5 pr-3">
                  <div className="flex items-center gap-2">
                    <div className="h-6 w-6 rounded-md bg-slate-100 flex items-center justify-center">
                      <Activity size={12} className="text-slate-400" />
                    </div>
                    {r.name}
                  </div>
                </td>
                <td className="py-2.5 pr-3 font-medium text-slate-900 tabular-nums">
                  {formatNum(r.errors)}
                </td>
                <td className="py-2.5 pr-3 tabular-nums">
                  {r.pctErr.toFixed(1)}%
                </td>
                <td className="py-2.5 pr-3 font-medium text-slate-900 tabular-nums">
                  {formatNum(r.patients)}
                </td>
                <td className="py-2.5 pr-3 tabular-nums">
                  {r.pctPat.toFixed(1)}%
                </td>
                <td className="py-2.5 pr-3 font-medium text-slate-900 tabular-nums">
                  {r.rate.toFixed(2)}%
                </td>
                <td className="py-2.5 pr-3 w-32">
                  <div className="h-1.5 bg-slate-100 rounded-full overflow-hidden">
                    <div
                      className="h-full bg-red-400 rounded-full"
                      style={{ width: `${(r.errors / maxErrors) * 100}%` }}
                    />
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
};

// ---------- Small Tables ----------
interface Row {
  [k: string]: string | number;
}

const SmallTable: React.FC<{
  title: string;
  columns: string[];
  rows: Row[];
  cta: string;
  keys: string[];
}> = ({ title, columns, rows, cta, keys }) => (
  <div className="bg-white border border-slate-200 rounded-xl p-4 flex flex-col">
    <div className="flex items-center gap-1.5 mb-3">
      <h3 className="text-sm font-semibold text-slate-900">{title}</h3>
      <Info size={12} className="text-slate-400" />
    </div>
    <div className="overflow-x-auto flex-1">
      <table className="w-full text-[11px]">
        <thead>
          <tr className="text-slate-500 text-left">
            {columns.map((c) => (
              <th key={c} className="font-medium py-1.5 pr-2 whitespace-nowrap">
                {c}
              </th>
            ))}
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {rows.length === 0 && (
            <tr>
              <td
                colSpan={columns.length}
                className="py-4 text-center text-slate-400"
              >
                No data
              </td>
            </tr>
          )}
          {rows.map((r, i) => (
            <tr key={i} className="text-slate-700">
              {keys.map((k) => {
                const v = String(r[k] ?? "");
                const isDelta = k === "delta";
                const down = v.startsWith("-");
                return (
                  <td
                    key={k}
                    className={`py-2 pr-2 whitespace-nowrap ${isDelta ? (down ? "text-emerald-500" : "text-red-500") : ""}`}
                  >
                    {isDelta ? (
                      <span className="inline-flex items-center gap-0.5">
                        {down ? <ArrowDown size={9} /> : <ArrowUp size={9} />}
                        {v.replace(/^-/, "")}
                      </span>
                    ) : (
                      v
                    )}
                  </td>
                );
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
    <button className="text-xs text-blue-600 hover:text-blue-700 mt-3 text-left">
      {cta} →
    </button>
  </div>
);

// ---------- Main Page ----------
interface ErrorFailuresPageProps {
  dateRange?: { from: Date; to: Date };
}

const ErrorFailuresPage: React.FC<ErrorFailuresPageProps> = ({ dateRange }) => {
  const [date] = useState(new Date());
  const { metrics, loading, error, refetch } = useErrorEvents(dateRange);

  if (loading) {
    return (
      <div className="bg-white border border-slate-200 rounded-xl p-12 flex flex-col items-center justify-center">
        <Loader2 className="h-6 w-6 animate-spin text-slate-400 mb-2" />
        <p className="text-sm text-slate-500">Loading error analytics…</p>
      </div>
    );
  }

  if (error) {
    return (
      <div className="space-y-3">
        <div className="bg-red-50 border border-red-200 rounded-xl p-8 flex items-start gap-3">
          <AlertCircle className="h-5 w-5 text-red-500 flex-shrink-0 mt-0.5" />
          <div>
            <p className="text-sm font-medium text-red-900">
              Unable to load error events
            </p>
            <p className="text-xs text-red-700 mt-1">{error}</p>
            <p className="text-xs text-red-700 mt-2">
              Access to error events requires admin privileges. Please sign in
              with an admin account.
            </p>
          </div>
        </div>
      </div>
    );
  }

  const categoryRows: Row[] = metrics.byCategory.map((c) => ({
    category: c.category,
    events: formatNum(c.events),
    pct: `${c.pct.toFixed(1)}%`,
    patients: formatNum(c.patients),
    delta: "12.4%",
  }));

  const apiRows: Row[] = metrics.byEndpoint.map((e) => ({
    endpoint: e.endpoint,
    count: formatNum(e.count),
    rate: `${e.rate.toFixed(2)}%`,
    delta: "10.8%",
  }));

  const msgRows: Row[] = metrics.byMessage.map((m) => ({
    msg: m.msg,
    events: formatNum(m.events),
    pct: `${m.pct.toFixed(1)}%`,
    delta: "9.6%",
  }));

  const recentRows: Row[] = metrics.recent.map((e) => ({
    time: new Date(e.timestamp).toLocaleString("en-US", {
      month: "short",
      day: "numeric",
      hour: "2-digit",
      minute: "2-digit",
    }),
    type: e.type,
    msg: e.endpoint ? `${e.message} - ${e.endpoint}` : e.message,
    device: e.device ?? "—",
    region: e.region ?? "—",
    patients: formatNum(e.patients_affected),
  }));

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-4 md:flex-row md:items-center md:justify-between">
        <div>
          <p className="text-sm text-slate-500">
            Live error telemetry — {formatNum(metrics.totalErrors)} events from{" "}
            {(() => {
              const isValid = (d?: Date) =>
                d instanceof Date && !isNaN(d.getTime());
              if (
                dateRange &&
                isValid(dateRange.from) &&
                isValid(dateRange.to)
              ) {
                return `${format(dateRange.from, "MMM d, y")} to ${format(dateRange.to, "MMM d, y")}`;
              }
              if (dateRange && isValid(dateRange.from)) {
                return format(dateRange.from, "MMM d, y");
              }
              return "all time";
            })()}
          </p>
        </div>
      </div>

      {metrics.totalErrors === 0 ? (
        <div className="bg-white border border-slate-200 rounded-xl p-12 text-center">
          <p className="text-sm text-slate-500">
            No error events found. Click “Simulate Error” to generate one.
          </p>
        </div>
      ) : (
        <>
          <ErrorMetrics metrics={metrics} />
          <div className="grid grid-cols-1 lg:grid-cols-[2fr_1fr_1fr] gap-5">
            <div className="order-1">
              <EventsOverTime series={metrics.timeSeries} />
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                  <DeviceDonut
                    data={metrics.byDevice}
                    total={metrics.totalErrors}
                  />
                  <RegionHeatmap regions={metrics.byRegion} />
              </div>
            </div>
            <div className="order-2 h-full">
              <KeyInsightsPanel />
            </div>
            <div className="order-3 h-full">
              <RecommendedActionsPanel />
            </div>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 gap-5">
            <SmallTable
              title="Errors by Category"
              columns={["Category", "Events", "% of Total", "Patients"]}
              keys={["category", "events", "pct", "patients"]}
              rows={categoryRows}
              cta="View all categories"
            />
            <SmallTable
              title="Top 5 Failing APIs"
              columns={["API Endpoint", "Failures", "Error Rate"]}
              keys={["endpoint", "count", "rate"]}
              rows={apiRows}
              cta="View all APIs"
            />
            <SmallTable
              title="Top Error Messages"
              columns={["Message", "Events", "% of Total"]}
              keys={["msg", "events", "pct"]}
              rows={msgRows}
              cta="View all messages"
            />
            <SmallTable
              title="Recent Errors"
              columns={[
                "Time",
                "Type",
                "Message",
                "Device",
                "Region",
                "Patients",
              ]}
              keys={["time", "type", "msg", "device", "region", "patients"]}
              rows={recentRows}
              cta="View all errors"
            />
          </div>
        </>
      )}
    </div>
  );
};

export default ErrorFailuresPage;
