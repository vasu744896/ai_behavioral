import React from "react";
// import {
//   Send,
//   UserPlus,
//   Smile,
//   CheckCircle2,
//   LogIn,
//   Info,
//   MessageCircle,
//   Mail,
//   Globe,
//   MoreHorizontal,
//   Lightbulb,
//   ArrowDown,
// } from "lucide-react";
import {
  ArrowDown,
  Info,
  UserCircle2,
  MessageCircle,
  Mail,
  Globe,
  Send,
  UserPlus,
  Smile,
  CheckCircle2,
  LogIn,
  Lightbulb,
  ChevronRight,
} from "lucide-react";

import { useFeatureAdoptionData } from "@/hooks/useFeatureAdoptionData";

interface Props {
  dateRange?: { from: Date; to: Date };
}

const metrics_old = [
  {
    icon: Send,
    iconBg: "bg-blue-100",
    iconColor: "text-blue-600",
    label: "Activation Rate",
    value: "70.0%",
    valueColor: "text-blue-600",
    sub: "Activated ÷ Total Unique Patients",
    compare: "70.0% vs Mar 1 – Mar 31, 2026",
    delta: "▲ 4.0 pp",
    deltaColor: "text-emerald-600",
  },
  {
    icon: UserPlus,
    iconBg: "bg-green-100",
    iconColor: "text-green-600",
    label: "New Activations",
    value: "1,295,000",
    valueColor: "text-green-600",
    sub: "Lifetime patient activations",
    compare: "▲ 12.6% vs Mar 1 – Mar 31, 2026",
    deltaColor: "text-emerald-600",
  },
  {
    icon: Smile,
    iconBg: "bg-emerald-100",
    iconColor: "text-emerald-600",
    label: "Offer Rate",
    value: "92.1%",
    valueColor: "text-emerald-600",
    sub: "Encounters where Malafi was offered",
    compare: "▲ 1.8 pp vs Mar 1 – Mar 31, 2026",
    deltaColor: "text-emerald-600",
  },
  {
    icon: CheckCircle2,
    iconBg: "bg-emerald-100",
    iconColor: "text-emerald-600",
    label: "Adoption Conversion Rate",
    value: "70.0%",
    valueColor: "text-emerald-600",
    sub: "Activated ÷ Offered",
    compare: "▲ 2.5 pp vs Mar 1 – Mar 31, 2026",
    deltaColor: "text-emerald-600",
  },
  {
    icon: LogIn,
    iconBg: "bg-cyan-100",
    iconColor: "text-cyan-600",
    label: "First Login Rate",
    value: "78.8%",
    valueColor: "text-cyan-600",
    sub: "Logged in ÷ Activated",
    compare: "▲ 3.6 pp vs Mar 1 – Mar 31, 2026",
    deltaColor: "text-emerald-600",
  },
];

const funnel = [
  { label: "Offered Malafi", patients: "1,850,000", pct: "100%" },
  { label: "Activated Account", patients: "1,295,000", pct: "70%" },
  { label: "Logged In", patients: "1,020,000", pct: "55%" },
  { label: "Completed Setup", patients: "910,000", pct: "49%" },
];

const trend = [
  { month: "Oct '25", val: 58.2 },
  { month: "Nov '25", val: 60.1 },
  { month: "Dec '25", val: 61.3 },
  { month: "Jan '26", val: 63.7 },
  { month: "Feb '26", val: 65.3 },
  { month: "Mar '26", val: 66.0 },
  { month: "Apr '26", val: 70.0 },
];

const severityColor: Record<string, string> = {
  high: "bg-red-100 text-red-700 border-red-200",
  medium: "bg-amber-100 text-amber-700 border-amber-200",
  low: "bg-slate-100 text-slate-700 border-slate-200",
};

const segments = [
  { seg: "Overall", rate: 70, vs: "—", vsColor: "text-green-500" },
  { seg: "Age 18 – 34", rate: 78, vs: "+8.0 pp", vsColor: "text-emerald-600" },
  { seg: "Age 35 – 54", rate: 72, vs: "+2.0 pp", vsColor: "text-emerald-600" },
  { seg: "Age 55 – 64", rate: 60, vs: "-10.0 pp", vsColor: "text-rose-600" },
  { seg: "Age 65+", rate: 52, vs: "-18.0 pp", vsColor: "text-rose-600" },
  { seg: "English", rate: 73, vs: "+3.0 pp", vsColor: "text-emerald-600" },
  { seg: "Arabic", rate: 45, vs: "-25.0 pp", vsColor: "text-rose-600" },
];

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

const locations = [
  { loc: "Riyadh (Central)", rate: 82 },
  { loc: "Dammam / Al-Ahsa (Eastern)", rate: 74 },
  { loc: "Jeddah (Western)", rate: 61 },
  { loc: "Madinah (Western / North-West)", rate: 59 },
];

const channels = [
  {
    icon: UserPlus,
    name: "In-person sign up",
    rate: "76.0%",
    vs: "+6.0 pp",
    vsColor: "text-emerald-600",
  },
  {
    icon: MessageCircle,
    name: "SMS invite",
    rate: "64.0%",
    vs: "-6.0 pp",
    vsColor: "text-rose-600",
  },
  {
    icon: Mail,
    name: "Email invite",
    rate: "58.0%",
    vs: "-12.0 pp",
    vsColor: "text-rose-600",
  },
  {
    icon: Globe,
    name: "MNGHA website (self-service)",
    rate: "49.0%",
    vs: "-21.0 pp",
    vsColor: "text-rose-600",
  },
];

const insights = [
  "Activation rate improved to 70.0%, up 4.0 pp from March.",
  "Largest gap in activation rate is among patients age 65+.",
  "Clinic D, E, and F are below the overall average.",
  "In-clinic sign up has the highest activation rate.",
  "41% of patients activated on the same day they were offered MyChart.",
];

const MyChartAdoptionPage: React.FC<Props> = () => {
  const { screens, metrics, loading, error } = useFeatureAdoptionData();

  // Trend chart math
  const minVal = 40;
  const maxVal = 80;
  const chartW = 560;
  const chartH = 200;
  const padX = 40;
  const padY = 20;
  const points = trend.map((p, i) => {
    const x = padX + (i * (chartW - padX * 2)) / (trend.length - 1);
    const y =
      padY + ((maxVal - p.val) / (maxVal - minVal)) * (chartH - padY * 2);
    return { x, y, ...p };
  });
  const path = points
    .map((p, i) => `${i === 0 ? "M" : "L"} ${p.x} ${p.y}`)
    .join(" ");

  return (
    <div className="space-y-5">
      {/* Metric Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-4">
        {metrics_old.map((m) => {
          const Icon = m.icon;
          return (
            <div
              key={m.label}
              className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm"
            >
              <div className="flex items-center gap-2 mb-2">
                <div
                  className={`h-7 w-7 rounded-lg flex items-center justify-center ${m.iconBg}`}
                >
                  <Icon size={14} className={m.iconColor} />
                </div>
                <span className="text-xs font-medium text-slate-700">
                  {m.label}
                </span>
              </div>
              <div className={`text-2xl font-bold ${m.valueColor}`}>
                {m.value}
              </div>
              <div className="text-[11px] text-slate-500 mt-1">{m.sub}</div>
              <div className={`text-[11px] mt-2 ${m.deltaColor}`}>
                {m.compare}
              </div>
              {m.delta && (
                <div className={`text-[11px] ${m.deltaColor}`}>{m.delta}</div>
              )}
            </div>
          );
        })}
      </div>

      {/* Row 2: Funnel | Trend | Segments */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        {/* Funnel */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <div className="flex items-center gap-1.5 mb-3">
            <h3 className="text-sm font-semibold text-slate-900">
              Adoption Funnel
            </h3>
            <Info size={12} className="text-slate-400" />
          </div>
          <div className="grid grid-cols-3 text-[11px] font-medium text-slate-500 mb-2 px-1">
            <span></span>
            <span className="text-right">Patients</span>
            <span className="text-right">% of Offered</span>
          </div>
          <div className="space-y-2">
            {funnel.map((f, i) => (
              <React.Fragment key={f.label}>
                <div className="grid grid-cols-3 items-center gap-2">
                  <div className="bg-blue-100 text-blue-800 rounded-lg px-3 py-2 text-xs font-medium flex items-center gap-1.5">
                    <span className="text-blue-500">→</span>
                    {f.label}
                  </div>
                  <div className="text-right text-xs text-slate-700 font-medium">
                    {f.patients}
                  </div>
                  <div className="text-right text-xs text-slate-700 font-medium">
                    {f.pct}
                  </div>
                </div>
                {i < funnel.length - 1 && (
                  <div className="flex justify-start pl-12">
                    <ArrowDown size={12} className="text-slate-400" />
                  </div>
                )}
              </React.Fragment>
            ))}
          </div>
        </div>

        {/* Trend */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <div className="flex items-center gap-1.5 mb-3">
            <h3 className="text-sm font-semibold text-slate-900">
              Adoption Rate Over Time
            </h3>
            <Info size={12} className="text-slate-400" />
          </div>
          <svg
            viewBox={`0 0 ${chartW} ${chartH + 30}`}
            className="w-full h-auto"
          >
            {[40, 50, 60, 70, 80].map((v) => {
              const y =
                padY + ((maxVal - v) / (maxVal - minVal)) * (chartH - padY * 2);
              return (
                <g key={v}>
                  <line
                    x1={padX}
                    x2={chartW - 10}
                    y1={y}
                    y2={y}
                    stroke="#f1f5f9"
                  />
                  <text x={5} y={y + 3} fontSize={10} fill="#94a3b8">
                    {v}%
                  </text>
                </g>
              );
            })}
            <path
              d={path}
              fill="none"
              stroke="#10b981"
              strokeWidth={2.5}
              strokeLinecap="round"
              strokeLinejoin="round"
            />
            {points.map((p, i) => (
              <g key={i}>
                <circle cx={p.x} cy={p.y} r={4} fill="#095539" />
                <text
                  x={p.x}
                  y={p.y - 10}
                  fontSize={10}
                  fill="#475569"
                  textAnchor="middle"
                >
                  {p.val}%
                </text>
                <text
                  x={p.x}
                  y={chartH + 15}
                  fontSize={10}
                  fill="#94a3b8"
                  textAnchor="middle"
                >
                  {p.month}
                </text>
              </g>
            ))}
          </svg>
          <div className="flex justify-center mt-2 text-[11px] text-slate-500 gap-1.5">
            <span className="inline-block w-2 h-2 rounded-full bg-blue-600 mt-1"></span>
            Activation Rate (%)
          </div>
        </div>

        {/* Segments */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <div className="flex items-center gap-1.5 mb-3">
            <h3 className="text-sm font-semibold text-slate-900">
              Adoption Rate by Patient Segment
            </h3>
            <Info size={12} className="text-slate-400" />
          </div>
          <div className="grid grid-cols-12 text-[11px] font-medium text-slate-500 mb-2 px-1">
            <span className="col-span-3">Segment</span>
            <span className="col-span-3">Activation Rate</span>
            <span className="col-span-4"></span>
            <span className="col-span-2 text-right">vs Overall</span>
          </div>
          <div className="space-y-2">
            {segments.map((s) => (
              <div key={s.seg} className="grid grid-cols-12 items-center gap-2">
                <span className="col-span-3 text-xs text-slate-700">
                  {s.seg}
                </span>
                <span className="col-span-3 text-xs text-slate-700 font-medium">
                  {s.rate}.0%
                </span>
                <div className="col-span-4 h-2 bg-slate-100 rounded-full overflow-hidden">
                  <div
                    className="h-full bg-green-600 rounded-full"
                    style={{ width: `${s.rate}%` }}
                  ></div>
                </div>
                <span
                  className={`col-span-2 text-right text-xs font-medium ${s.vsColor}`}
                >
                  {s.vs}
                </span>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Row 3: Locations | Channels | Time + Insights */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        {/* Locations */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <div className="flex items-center gap-1.5 mb-3">
            <h3 className="text-sm font-semibold text-slate-900">
              Adoption Rate by Location (Top 10)
            </h3>
            <Info size={12} className="text-slate-400" />
          </div>
          <div className="grid grid-cols-12 text-[11px] font-medium text-slate-500 mb-2">
            <span className="col-span-3">Location</span>
            <span className="col-span-9 text-right">Activation Rate</span>
          </div>
          <div className="space-y-1.5">
            {locations.map((l) => (
              <div key={l.loc} className="grid grid-cols-12 items-center gap-2">
                <span className="col-span-3 text-xs text-slate-700">
                  {l.loc}
                </span>
                <div className="col-span-7 h-3 bg-slate-100 rounded-sm overflow-hidden">
                  <div
                    className="h-full bg-green-600"
                    style={{ width: `${l.rate}%` }}
                  ></div>
                </div>
                <span className="col-span-2 text-right text-xs text-slate-700 font-medium">
                  {l.rate}.0%
                </span>
              </div>
            ))}
          </div>
          <div className="grid grid-cols-12 mt-2 text-[10px] text-slate-400">
            <span className="col-span-3"></span>
            <span className="col-span-9 flex justify-between pr-12">
              <span>0%</span>
              <span>25%</span>
              <span>50%</span>
              <span>75%</span>
              <span>100%</span>
            </span>
          </div>
        </div>

        {/* Channels */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <div className="flex items-center gap-1.5 mb-3">
            <h3 className="text-sm font-semibold text-slate-900">
              Adoption Rate by Channel
            </h3>
            <Info size={12} className="text-slate-400" />
          </div>
          <div className="grid grid-cols-12 text-[11px] font-medium text-slate-500 mb-2">
            <span className="col-span-6">Channel</span>
            <span className="col-span-3 text-right">Activation Rate</span>
            <span className="col-span-3 text-right">vs Overall</span>
          </div>
          <div className="space-y-3">
            {channels.map((c) => {
              const Icon = c.icon;
              return (
                <div
                  key={c.name}
                  className="grid grid-cols-12 items-center gap-2"
                >
                  <div className="col-span-6 flex items-center gap-2">
                    <Icon size={14} className="text-slate-500" />
                    <span className="text-xs text-slate-700">{c.name}</span>
                  </div>
                  <span className="col-span-3 text-right text-xs text-slate-700 font-medium">
                    {c.rate}
                  </span>
                  <span
                    className={`col-span-3 text-right text-xs font-medium ${c.vsColor}`}
                  >
                    {c.vs}
                  </span>
                </div>
              );
            })}
          </div>
        </div>

        {/* Time + Insights */}
        <div className="space-y-4">
          <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
            <div className="flex items-center gap-1.5 mb-3">
              <h3 className="text-sm font-semibold text-slate-900">
                Time to Activation (Offer to Activation)
              </h3>
              <Info size={12} className="text-slate-400" />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="bg-slate-50 rounded-lg p-3">
                <div className="text-[11px] text-slate-500">
                  Median Time to Activation
                </div>
                <div className="text-2xl font-bold text-slate-900 mt-1">
                  2.3 <span className="text-sm font-medium">days</span>
                </div>
                <div className="text-[10px] text-slate-500 mt-1">
                  vs Mar 1 – Mar 31, 2026
                </div>
                <div className="text-[11px] text-emerald-600 mt-1">
                  ▼ 0.2 days
                </div>
              </div>
              <div className="bg-slate-50 rounded-lg p-3">
                <div className="text-[11px] text-slate-500">
                  Same-day Activation Rate
                </div>
                <div className="text-2xl font-bold text-slate-900 mt-1">
                  41.0%
                </div>
                <div className="text-[10px] text-slate-500 mt-1">
                  vs Mar 1 – Mar 31, 2026
                </div>
                <div className="text-[11px] text-emerald-600 mt-1">
                  ▲ 2.7 pp
                </div>
              </div>
            </div>
          </div>

          {/* <div className="flex items-center gap-1.5 mb-3">
              <Lightbulb size={14} className="text-amber-500" />
              <h3 className="text-sm font-semibold text-slate-900">
                Key Insights
              </h3>
            </div> */}

          {/* ── Top AI Insights ─────────────────────────────────────────── */}
          <div className="bg-white rounded-xl border border-slate-200 p-5">
            <h3 className="text-base font-semibold text-slate-900">
              Key Insights
            </h3>

            {loading && (
              <div className="text-xs text-slate-500 mt-4">
                Loading insights…
              </div>
            )}

            {error && (
              <div className="text-xs text-red-600 mt-4">
                Could not load insights: {error}
              </div>
            )}

            {!loading && !error && screens.length === 0 && (
              <div className="text-xs text-slate-500 mt-4">
                No insights available yet.
              </div>
            )}

            <div className="mt-4 space-y-2">
              {screens.map((d) => (
                <div
                  key={d.id}
                  className="border border-slate-200 rounded-lg p-3 hover:bg-slate-50 transition-colors cursor-pointer"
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
                        <p className="text-xs text-slate-500 mt-1">
                          {d.reason}
                        </p>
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
      </div>
    </div>
  );
};

export default MyChartAdoptionPage;
