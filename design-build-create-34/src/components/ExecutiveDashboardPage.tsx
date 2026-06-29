import React, { useState } from "react";

import {
  Calendar,
  Filter,
  Users,
  UsersRound,
  RefreshCw,
  CheckCircle2,
  ShieldAlert,
  TrendingUp,
  TrendingDown,
  ArrowUp,
  ArrowDown,
  Sparkles,
  Bell,
  CheckSquare,
  Zap,
  Activity,
  Target,
  CalendarCheck,
  FlaskConical,
  Pill,
  MessageSquare,
  ClipboardList,
  HeartPulse,
  CreditCard,
  Stethoscope,
  AlertCircle,
  Star,
  Lightbulb,
  ArrowRight,
  Info,
  HelpCircle,
} from "lucide-react";

import { useNavigate } from "react-router-dom";
import ChronicConditionsList, { MultimorbidityProfile } from "./ChronicConditionsList";



// ─────────────────────────────────────────────────────────────────────────────
// MOCK DATA — replace with useExecutiveDashboard() once backend is ready
// ─────────────────────────────────────────────────────────────────────────────

const headlineMetrics = [
  {
    label: "Active Patients",
    value: "56,842",
    delta: "8.6%",
    deltaDir: "up" as const,
    deltaWindow: "vs Prev Month",
    icon: UsersRound,
    iconBg: "bg-violet-50",
    iconColor: "text-violet-500",
    tooltip: "Monthly active patients in the latest reporting month..",
  },
  {
    label: "Engaged Patients",
    value: "32,514",
    sub: "57.1% of Active",
    delta: "10.2%",
    deltaDir: "up" as const,
    deltaWindow: "vs Prev Month",
    icon: Users,
    iconBg: "bg-emerald-50",
    iconColor: "text-emerald-500",
    tooltip: "Patients who completed a meaningful action (booked appointment, viewed lab results, sent message, etc.) in the period.",
  },
  {
    label: "Retention (30-Day)",
    value: "61.4%",
    delta: "6.1%",
    deltaDir: "up" as const,
    deltaWindow: "vs Prev Month",
    icon: RefreshCw,
    iconBg: "bg-blue-50",
    iconColor: "text-blue-500",
    tooltip: "Percentage of patients who returned to the app within 30 days of their previous session.",
  },
  {
    label: "Avg. Sessions / Patient",
    value: "4.8",
    delta: "12.3%",
    deltaDir: "up" as const,
    deltaWindow: "vs Prev Month",
    icon: CheckCircle2,
    iconBg: "bg-violet-50",
    iconColor: "text-violet-500",
    tooltip: "Average number of sessions per active patient across the selected period.",
  },
  {
    label: "AI Risk Score (High)",
    value: "7.2%",
    delta: "1.3%",
    deltaDir: "down" as const,
    deltaWindow: "vs Prev Month",
    icon: ShieldAlert,
    iconBg: "bg-rose-50",
    iconColor: "text-rose-500",
    tooltip: "Percentage of patients identified as elevated drop-off risk by the LightGBM prediction model.",
  },
];

const engagementSeries = [
  { day: "May 12", active: 42500, engaged: 22800 },
  { day: "May 13", active: 44800, engaged: 24500 },
  { day: "May 14", active: 46200, engaged: 26100 },
  { day: "May 15", active: 47900, engaged: 27600 },
  { day: "May 16", active: 50100, engaged: 29200 },
  { day: "May 17", active: 53400, engaged: 31000 },
  { day: "May 18", active: 56842, engaged: 32514 },
];

const featureUsage = [
  { name: "Appointments",      icon: CalendarCheck,  users: 41892, pct: 73.7, trend: 9.1,  trendDir: "up" as const },
  { name: "Lab Results",       icon: FlaskConical,   users: 36210, pct: 63.7, trend: 7.3,  trendDir: "up" as const },
  { name: "Medications",       icon: Pill,           users: 28654, pct: 50.4, trend: 5.5,  trendDir: "up" as const },
  { name: "Messages",          icon: MessageSquare,  users: 22118, pct: 38.9, trend: 3.8,  trendDir: "up" as const },
  { name: "Care Plan",         icon: ClipboardList,  users: 15936, pct: 28.0, trend: 2.6,  trendDir: "up" as const },
  { name: "Health Records",    icon: HeartPulse,     users: 13842, pct: 24.3, trend: -1.2, trendDir: "down" as const },
  { name: "Digital Payments",  icon: CreditCard,     users: 11207, pct: 19.7, trend: 1.0,  trendDir: "up" as const },
  { name: "Symptom Checker",   icon: Stethoscope,    users: 8543,  pct: 15.0, trend: 0.6,  trendDir: "up" as const },
];

const featurePerformance = {
  total: 32,
  segments: [
    { label: "High Impact",        count: 12, pct: 37.5, color: "#10b981", sub: "Strong usage & engagement",   icon: TrendingUp,   iconColor: "text-emerald-500" },
    { label: "Needs Improvement",  count: 12, pct: 37.5, color: "#3b82f6", sub: "Low usage or drop in engagement", icon: AlertCircle, iconColor: "text-blue-500" },
    { label: "Underperforming",    count: 8,  pct: 25.0, color: "#f59e0b", sub: "Low usage & low impact",      icon: TrendingDown, iconColor: "text-amber-500" },
  ],
};

// ─────────────────────────────────────────────────────────────────────────────
// Outcomes Impact — clinical & financial outcomes driven by engagement
// ─────────────────────────────────────────────────────────────────────────────

const outcomes = [
  {
    label: "ER Visit Rate",
    icon: UsersRound,
    iconColor: "text-rose-500",
    iconBg: "bg-rose-50",
    delta: "8.7%",
    deltaDir: "down" as const,
    deltaColor: "text-emerald-600",   // down = good for ER visits
    window: "vs Prior 28 Days",
    tooltip: "Share of engaged patients with an emergency department visit in the period. A decrease is a positive outcome.",
  },
  {
    label: "Hospital Admissions",
    icon: HeartPulse,
    iconColor: "text-emerald-500",
    iconBg: "bg-emerald-50",
    delta: "6.3%",
    deltaDir: "down" as const,
    deltaColor: "text-emerald-600",   // down = good for admissions
    window: "vs Prior 28 Days",
    tooltip: "Inpatient admissions among engaged patients. A reduction indicates better preventive care and self-management.",
  },
  {
    label: "Care Plan Adherence",
    icon: CheckCircle2,
    iconColor: "text-amber-500",
    iconBg: "bg-amber-50",
    delta: "14.6%",
    deltaDir: "up" as const,
    deltaColor: "text-rose-600",      // up here flagged red per screenshot (alert)
    window: "vs Prior 28 Days",
    tooltip: "Percentage of patients following their assigned care plan activities. Trend flagged for review.",
  },
  {
    label: "Potential Cost Savings",
    icon: CreditCard,
    iconColor: "text-blue-500",
    iconBg: "bg-blue-50",
    delta: "$1.42M",
    deltaDir: "up" as const,
    deltaColor: "text-blue-600",      // blue for monetary highlight
    window: "vs Prior 28 Days",
    showArrow: false,
    tooltip: "Estimated avoided cost from reduced ER visits, fewer admissions and improved adherence, modelled on engaged cohort.",
  },
];

const OutcomesImpactCard: React.FC = () => {
  const navigate = useNavigate();

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 flex flex-col">
      <CardTitleWithInfo
        title="Outcomes Impact"
        subtitle="Behavioral engagement driving measurable outcomes."
        tooltip="Clinical and financial outcomes attributable to digital engagement. Improvements in ER visits and admissions reduce cost; care plan adherence trend is highlighted when it deviates from expected."
      />

      <div className="mt-4 flex-1 space-y-1">
        {outcomes.map((o) => {
          const Icon = o.icon;
          const ArrowIcon = o.deltaDir === "up" ? ArrowUp : ArrowDown;
          const showArrow = o.showArrow !== false;
          return (
            <div
              key={o.label}
              className="group relative flex items-center justify-between gap-3 py-3 px-2 -mx-2 rounded-lg hover:bg-slate-50/60 transition-colors cursor-help"
            >
              {/* Left: icon + label */}
              <div className="flex items-center gap-3 min-w-0">
                <div className={`h-9 w-9 rounded-lg ${o.iconBg} flex items-center justify-center shrink-0`}>
                  <Icon size={16} className={o.iconColor} />
                </div>
                <span className="text-sm font-medium text-slate-700 truncate">{o.label}</span>
              </div>

              {/* Right: delta + window */}
              <div className="text-right shrink-0">
                <div className={`flex items-center justify-end gap-1 text-sm font-bold tabular-nums ${o.deltaColor}`}>
                  {showArrow && <ArrowIcon size={13} strokeWidth={2.5} />}
                  {o.delta}
                </div>
                <div className="text-[10px] text-slate-400 mt-0.5">{o.window}</div>
              </div>

              {/* Styled hover tooltip (matches HelpCircle style) */}
              <div className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 -top-1 -translate-y-full z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
                {o.tooltip}
                <span className="absolute -bottom-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
              </div>
            </div>
          );
        })}
      </div>

      {/* Footer link */}
      <button
        onClick={() => navigate("/chronic-conditions")}
        className="mt-4 pt-3 border-t border-slate-100 text-xs font-semibold text-violet-600 hover:text-violet-700 flex items-center gap-1.5 group/link transition-colors"
      >
        View outcomes report
        <ArrowRight size={12} className="transition-transform group-hover/link:translate-x-0.5" />
      </button>
    </div>
  );
};

const aiInsights = [
  {
    id: "appointment-trend",  // ← this one triggers the modal
    icon: TrendingUp,
    iconBg: "bg-emerald-50",
    iconColor: "text-emerald-500",
    title: "Rising Trend: Appointment Booking",
    description:
      "Appointment bookings increased 9.1% this week, driving higher return visits.",
    badge: "Opportunity",
    badgeBg: "bg-emerald-50",
    badgeColor: "text-emerald-700",
  },
  {
    id: "lab-results-drop",  // ← this one triggers the modal
    icon: TrendingDown,
    iconBg: "bg-amber-50",
    iconColor: "text-amber-500",
    title: "Drop in Lab Results Engagement",
    description:
      "Lab Results views decreased 4.2% among patients 60+. Simplify result summaries and improve notifications.",
    badge: "Attention",
    badgeBg: "bg-amber-50",
    badgeColor: "text-amber-700",
  },
  {
    id: "at-risk-cohort",  // ← this one triggers the modal
    icon: ShieldAlert,
    iconBg: "bg-violet-50",
    iconColor: "text-violet-500",
    title: "At Risk: Disengaged Patients",
    description:
      "4,098 patients have not used the app in 30+ days. AI predicts high risk of churn.",
    badge: "At Risk",
    badgeBg: "bg-rose-50",
    badgeColor: "text-rose-700",
  },
  {
    id: "most-engaged-cohort",  // ← this one triggers the modal
    icon: Star,
    iconBg: "bg-blue-50",
    iconColor: "text-blue-500",
    title: "Most Engaged Cohort",
    description:
      "Patients aged 30–45 are 22% more likely to complete care plan activities.",
    badge: "Insight",
    badgeBg: "bg-blue-50",
    badgeColor: "text-blue-700",
  },
];

const journeyFunnel = [
  { stage: "Login",                users: 56842, pct: 98 },
  { stage: "Explored Key Action",  users: 38621, pct: 68 },
  { stage: "Started Key Action",   users: 22914, pct: 40.3 },
  { stage: "Completed Key Action", users: 15642, pct: 27.5 },
  { stage: "Confirmed",            users: 11208, pct: 19.7 },
];

const engagementDrivers = [
  { name: "Push Notifications Enabled", icon: Bell,         lift: 2.6 },
  { name: "Completed Profile",          icon: CheckSquare,  lift: 2.2 },
  { name: "Used 3+ Features",           icon: Zap,          lift: 1.9 },
  { name: "Viewed Lab Results",         icon: FlaskConical, lift: 1.8 },
  { name: "Set Health Goal",            icon: Target,       lift: 1.6 },
];

const recommendations = [
  {
    icon: FlaskConical,
    iconColor: "text-blue-600",
    iconBg: "bg-blue-50",
    title: "Improve Lab Results Experience",
    description: "Simplify language, add trend visuals and proactive result notifications.",
  },
  {
    icon: RefreshCw,
    iconColor: "text-emerald-600",
    iconBg: "bg-emerald-50",
    title: "Re-engage At-Risk Patients",
    description: "Launch targeted campaigns for 4,098 inactive patients.",
  },
  {
    icon: Sparkles,
    iconColor: "text-violet-600",
    iconBg: "bg-violet-50",
    title: "Promote High-Value Features",
    description: "Increase visibility of Care Plan and Health Records.",
  },
  {
    icon: CheckCircle2,
    iconColor: "text-amber-600",
    iconBg: "bg-amber-50",
    title: "Enhance Onboarding",
    description: "Guide new patients to complete profile and set health goals.",
  },
  {
    icon: UsersRound,
    iconColor: "text-rose-600",
    iconBg: "bg-rose-50",
    title: "Leverage AI Personalization",
    description: "Deliver personalized content and reminders based on behavior.",
  },
];

// ─────────────────────────────────────────────────────────────────────────────
// Reusable: Card title with hover-explainer info icon
// ─────────────────────────────────────────────────────────────────────────────

const CardTitleWithInfo: React.FC<{
  title: string;
  subtitle?: string;
  tooltip: string;
}> = ({ title, subtitle, tooltip }) => (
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
  </div>
);

// ─────────────────────────────────────────────────────────────────────────────
// Reusable: Floating tooltip for SVG/data points
// ─────────────────────────────────────────────────────────────────────────────

interface TooltipState {
  x: number;
  y: number;
  content: React.ReactNode;
}

const FloatingTooltip: React.FC<{ tooltip: TooltipState | null }> = ({ tooltip }) => {
  if (!tooltip) return null;
  return (
    <div
      className="absolute z-50 pointer-events-none bg-slate-900 text-white text-[11px] px-3 py-2 rounded-lg shadow-xl whitespace-nowrap"
      style={{
        left: tooltip.x,
        top: tooltip.y,
        transform: "translate(-50%, calc(-100% - 8px))",
      }}
    >
      {tooltip.content}
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────

const ExecutiveDashboardPage: React.FC = () => {
  const navigate = useNavigate();
  return (
    <div className="space-y-5">
      {/* ── Headline metric cards (5 across) ───────────────────────────── */}
      <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-5 gap-4">
        {headlineMetrics.map((m, index) => {
          const Icon = m.icon;
          const isUp = m.deltaDir === "up";
          const isRisk = m.label.includes("Risk");
          const goodDir = isRisk ? !isUp : isUp;
          const deltaColor = goodDir ? "text-emerald-600" : "text-rose-600";
          const ArrowIcon = isUp ? ArrowUp : ArrowDown;
          const isFirst = index === 0;

          return (
            <div
              key={m.label}
              className="bg-white rounded-xl border border-slate-200 p-4 group relative hover:border-slate-300 transition-colors"
              onClick={isFirst ? () => navigate("/active-patients") : undefined}
              style={{ cursor: isFirst ? "pointer" : "default" }}
            >
              <div className="flex items-start gap-3">
                <div className={`h-12 w-12 rounded-full flex items-center justify-center shrink-0 ${m.iconBg}`}>
                  <Icon size={20} className={m.iconColor} />
                </div>
                <div className="flex-1 min-w-0">
                  <div className="text-xs text-slate-500 flex items-center gap-1">
                    {m.label}
                    <HelpCircle size={10} className="text-slate-300" />
                  </div>
                  <div className="text-2xl font-bold text-slate-900 mt-0.5 tabular-nums">{m.value}</div>
                  {m.sub && <div className="text-[11px] text-slate-500 mt-0.5">{m.sub}</div>}
                  <div className={`mt-1.5 flex items-center gap-1 text-xs font-medium ${deltaColor}`}>
                    <ArrowIcon size={12} />
                    {m.delta}
                    <span className="text-slate-400 font-normal ml-0.5">{m.deltaWindow}</span>
                  </div>
                </div>
              </div>

              {/* Hover tooltip */}
              <div className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 -bottom-2 translate-y-full z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-xl pointer-events-none">
                {m.tooltip}
                <span className="absolute -top-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
              </div>
            </div>
          );
        })}
      </div>

      {/* ── Row 2 ────────────────────────────────────────────────────── */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-5 items-stretch">
        <PatientJourneyFunnel />
        <EngagementDriversCard />
        <AIInsightsCard />
      </div>

      {/* ── Row 3 ────────────────────────────────────────────────────── */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-5 items-stretch">
        <ChronicConditionsList from="executive-summary" numOffset={5} />
        <MultimorbidityProfile totalPatients={56842} />
        {/* <FeaturePerformanceDonut /> */}
        <OutcomesImpactCard />
      </div>

      {/* ── Recommendations ──────────────────────────────────────────── */}
      <div className="bg-white rounded-xl border border-slate-200 p-5">
        <div className="flex items-center gap-2 mb-4">
          <div className="h-9 w-9 rounded-lg bg-violet-50 flex items-center justify-center">
            <Lightbulb size={18} className="text-violet-500" />
          </div>
          <h2 className="text-base font-semibold text-slate-900">Recommendations for MNGHA</h2>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-3">
          {recommendations.map((r) => {
            const Icon = r.icon;
            return (
              <div
                key={r.title}
                className="border border-slate-200 rounded-lg p-3.5 hover:border-slate-300 hover:bg-slate-50/50 transition-colors cursor-pointer flex flex-col gap-2"
              >
                <div className="flex items-start gap-2.5">
                  <div className={`h-8 w-8 rounded-lg ${r.iconBg} flex items-center justify-center shrink-0`}>
                    <Icon size={15} className={r.iconColor} />
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="text-xs font-semibold text-slate-800 leading-snug">{r.title}</div>
                    <div className="text-[11px] text-slate-500 mt-1 leading-relaxed">{r.description}</div>
                  </div>
                </div>
                <ArrowRight size={14} className="text-slate-400 ml-auto" />
              </div>
            );
          })}
        </div>
      </div>

      {/* ── Footer ───────────────────────────────────────────────────── */}
      <div className="flex items-center justify-between flex-wrap gap-2 px-1 pt-1 text-xs text-slate-500">
        <div className="flex items-center gap-2">
          <span className="font-medium text-slate-600">Malafi Behavioral Analysis Application</span>
          <span className="text-slate-300">|</span>
          <span>Empowering data-driven decisions to improve patient engagement and outcomes</span>
        </div>
        <div className="flex items-center gap-1.5 text-violet-600">
          <Sparkles size={12} />
          <span className="font-medium">Powered by AI</span>
        </div>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Engagement Over Time — with point-hover tooltips
// ─────────────────────────────────────────────────────────────────────────────

const EngagementOverTime: React.FC = () => {
  const [tooltip, setTooltip] = useState<TooltipState | null>(null);
  const [containerRect, setContainerRect] = useState<DOMRect | null>(null);

  const W = 480;
  const H = 280;
  const pad = { l: 50, r: 16, t: 30, b: 36 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;
  const allValues = engagementSeries.flatMap((s) => [s.active, s.engaged]);
  const maxV = Math.max(...allValues);
  const yMax = Math.ceil(maxV / 10000) * 10000;

  const xs = (i: number) => pad.l + (i / Math.max(1, engagementSeries.length - 1)) * innerW;
  const ys = (v: number) => pad.t + innerH - (v / yMax) * innerH;

  const buildPath = (key: "active" | "engaged") =>
    engagementSeries.map((p, i) => `${i === 0 ? "M" : "L"} ${xs(i)} ${ys(p[key])}`).join(" ");

  const buildArea = (key: "active" | "engaged") => {
    const points = engagementSeries.map((p, i) => `${xs(i)} ${ys(p[key])}`);
    const last = engagementSeries.length - 1;
    return `M ${xs(0)} ${pad.t + innerH} L ${points.join(" L ")} L ${xs(last)} ${pad.t + innerH} Z`;
  };

  const yTicks = Array.from({ length: 7 }, (_, i) => Math.round((yMax / 6) * i));

  // Convert SVG coords to container-relative pixel coords for tooltip positioning
  const handlePointEnter = (evt: React.MouseEvent, p: typeof engagementSeries[0]) => {
    const svg = evt.currentTarget.closest("svg")!;
    const rect = svg.getBoundingClientRect();
    const target = evt.currentTarget as SVGCircleElement;
    const cx = parseFloat(target.getAttribute("cx") || "0");
    const cy = parseFloat(target.getAttribute("cy") || "0");
    const scaleX = rect.width / W;
    const scaleY = rect.height / H;
    setTooltip({
      x: cx * scaleX,
      y: cy * scaleY,
      content: (
        <div>
          <div className="font-semibold mb-1">{p.day}</div>
          <div className="flex items-center gap-2">
            <span className="h-1.5 w-1.5 rounded-full bg-violet-400" />
            Active: <span className="font-semibold tabular-nums">{p.active.toLocaleString()}</span>
          </div>
          <div className="flex items-center gap-2">
            <span className="h-1.5 w-1.5 rounded-full bg-blue-400" />
            Engaged: <span className="font-semibold tabular-nums">{p.engaged.toLocaleString()}</span>
          </div>
          <div className="text-slate-400 mt-1">
            Engagement rate: <span className="font-semibold">{((p.engaged / p.active) * 100).toFixed(1)}%</span>
          </div>
        </div>
      ),
    });
  };

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 flex flex-col relative">
      <CardTitleWithInfo
        title="Engagement Over Time"
        tooltip="Daily count of Active (any login) and Engaged (completed meaningful action) patients. Hover any point to see exact values and the engagement rate for that day."
      />

      <div className="flex items-center gap-4 mt-2 text-xs text-slate-600">
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-violet-500" /> Active Patients
        </span>
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-full bg-blue-500" /> Engaged Patients
        </span>
      </div>

      <div className="relative flex-1 mt-2">
        <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-auto">
          <defs>
            <linearGradient id="active-fill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#8b5cf6" stopOpacity="0.18" />
              <stop offset="100%" stopColor="#8b5cf6" stopOpacity="0" />
            </linearGradient>
            <linearGradient id="engaged-fill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#3b82f6" stopOpacity="0.15" />
              <stop offset="100%" stopColor="#3b82f6" stopOpacity="0" />
            </linearGradient>
          </defs>

          {yTicks.map((v) => (
            <g key={v}>
              <line x1={pad.l} x2={W - pad.r} y1={ys(v)} y2={ys(v)} stroke="#f1f5f9" />
              <text x={pad.l - 8} y={ys(v) + 4} textAnchor="end" fontSize="11" fill="#94a3b8">
                {v >= 1000 ? `${v / 1000}K` : v}
              </text>
            </g>
          ))}

          <path d={buildArea("active")} fill="url(#active-fill)" />
          <path d={buildArea("engaged")} fill="url(#engaged-fill)" />

          <path d={buildPath("active")} fill="none" stroke="#8b5cf6" strokeWidth="2.5" />
          <path d={buildPath("engaged")} fill="none" stroke="#3b82f6" strokeWidth="2.5" />

          {/* Interactive data points */}
          {engagementSeries.map((p, i) => (
            <g key={p.day}>
              {/* Active point */}
              <circle
                cx={xs(i)}
                cy={ys(p.active)}
                r="6"
                fill="transparent"
                stroke="transparent"
                style={{ cursor: "pointer" }}
                onMouseEnter={(e) => handlePointEnter(e, p)}
                onMouseLeave={() => setTooltip(null)}
              />
              <circle
                cx={xs(i)}
                cy={ys(p.active)}
                r="4"
                fill="#fff"
                stroke="#8b5cf6"
                strokeWidth="2"
                pointerEvents="none"
              />
              {/* Engaged point */}
              <circle
                cx={xs(i)}
                cy={ys(p.engaged)}
                r="6"
                fill="transparent"
                stroke="transparent"
                style={{ cursor: "pointer" }}
                onMouseEnter={(e) => handlePointEnter(e, p)}
                onMouseLeave={() => setTooltip(null)}
              />
              <circle
                cx={xs(i)}
                cy={ys(p.engaged)}
                r="4"
                fill="#fff"
                stroke="#3b82f6"
                strokeWidth="2"
                pointerEvents="none"
              />
              <text x={xs(i)} y={H - 12} textAnchor="middle" fontSize="11" fill="#94a3b8">
                {p.day}
              </text>
            </g>
          ))}
        </svg>
        <FloatingTooltip tooltip={tooltip} />
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Feature Usage table — with row hover tooltips
// ─────────────────────────────────────────────────────────────────────────────

const FeatureUsageList: React.FC = () => {
  const maxUsers = Math.max(...featureUsage.map((f) => f.users));

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 flex flex-col">
      <CardTitleWithInfo
        title="Feature Usage (Top 8)"
        tooltip="Number of unique active patients who used each feature in the period, with week-over-week trend. Hover a row to see absolute counts and adoption rate."
      />

      <div className="grid grid-cols-[1fr_70px_60px_70px] gap-2 mt-3 pb-2 border-b border-slate-100 text-[11px] text-slate-500 font-medium">
        <span>Feature</span>
        <span className="text-right">Users</span>
        <span className="text-right">% of Active</span>
        <span className="text-right">Trend (vs prior week)</span>
      </div>

      <div className="divide-y divide-slate-50 flex-1">
        {featureUsage.map((f) => {
          const Icon = f.icon;
          const widthPct = (f.users / maxUsers) * 100;
          const isUp = f.trendDir === "up";
          return (
            <div
              key={f.name}
              className="grid grid-cols-[1fr_70px_60px_70px] gap-2 items-center py-2.5 group relative hover:bg-slate-50 rounded -mx-2 px-2 cursor-help"
              title={`${f.name}: ${f.users.toLocaleString()} patients used this feature (${f.pct.toFixed(1)}% of active). ${isUp ? "Up" : "Down"} ${Math.abs(f.trend).toFixed(1)}% vs prior week.`}
            >
              <div className="flex items-center gap-2 min-w-0">
                <div className="h-7 w-7 rounded-md bg-slate-50 flex items-center justify-center shrink-0">
                  <Icon size={14} className="text-slate-500" />
                </div>
                <span className="text-slate-700 truncate">{f.name}</span>
              </div>
              <div className="flex items-center justify-end gap-1.5">
                <span className="font-semibold text-slate-800 tabular-nums">
                  {f.users.toLocaleString()}
                </span>
              </div>
              <div className="flex items-center justify-end gap-1.5">
                <div className="flex-1 h-1.5 bg-slate-100 rounded-full overflow-hidden max-w-[40px]">
                  <div
                    className="h-full bg-violet-400 rounded-full"
                    style={{ width: `${widthPct}%` }}
                  />
                </div>
                <span className="text-[11px] text-slate-600 tabular-nums">
                  {f.pct.toFixed(1)}%
                </span>
              </div>
              <div className={`flex items-center justify-end gap-0.5 text-xs font-medium ${
                isUp ? "text-emerald-600" : "text-rose-600"
              }`}>
                {isUp ? <ArrowUp size={11} /> : <ArrowDown size={11} />}
                {Math.abs(f.trend).toFixed(1)}%
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Feature Performance — donut with segment hover tooltips
// ─────────────────────────────────────────────────────────────────────────────

const FeaturePerformanceDonut: React.FC = () => {
  const [tooltip, setTooltip] = useState<TooltipState | null>(null);
  const C = 2 * Math.PI * 60;
  let offset = 0;

  const handleSegmentEnter = (evt: React.MouseEvent, s: typeof featurePerformance.segments[0]) => {
    const svg = evt.currentTarget.closest("svg")!;
    const rect = svg.getBoundingClientRect();
    setTooltip({
      x: rect.width / 2,
      y: rect.height / 2,
      content: (
        <div>
          <div className="font-semibold mb-1">{s.label}</div>
          <div>Features: <span className="font-semibold">{s.count}</span></div>
          <div>Share: <span className="font-semibold">{s.pct.toFixed(1)}%</span></div>
          <div className="text-slate-400 mt-1 max-w-[180px] whitespace-normal">{s.sub}</div>
        </div>
      ),
    });
  };

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 flex flex-col">
      <CardTitleWithInfo
        title="Feature Performance"
        tooltip="All 32 features grouped into 3 buckets based on engagement, retention lift and outcomes. Hover a donut segment to see details."
      />

      <div className="flex items-center gap-5 mt-4 flex-1">
        <div className="relative aspect-square w-full max-w-[180px] shrink-0">
          <svg viewBox="0 0 160 160" className="h-full w-full -rotate-90">
            <circle cx="80" cy="80" r="60" fill="none" stroke="#f1f5f9" strokeWidth="22" />
            {featurePerformance.segments.map((s) => {
              const len = (s.pct / 100) * C;
              const seg = (
                <circle
                  key={s.label}
                  cx="80"
                  cy="80"
                  r="60"
                  fill="none"
                  stroke={s.color}
                  strokeWidth="22"
                  strokeDasharray={`${len} ${C - len}`}
                  strokeDashoffset={-offset}
                  style={{ cursor: "pointer" }}
                  onMouseEnter={(e) => handleSegmentEnter(e, s)}
                  onMouseLeave={() => setTooltip(null)}
                />
              );
              offset += len;
              return seg;
            })}
          </svg>
          <div className="absolute inset-0 flex flex-col items-center justify-center pointer-events-none">
            <div className="text-[11px] text-slate-500">Features</div>
            <div className="text-2xl font-bold text-slate-900 tabular-nums">{featurePerformance.total}</div>
            <div className="text-[11px] text-slate-500">Total</div>
          </div>
          <FloatingTooltip tooltip={tooltip} />
        </div>

        <div className="flex-1 space-y-3">
          {featurePerformance.segments.map((s) => (
            <div key={s.label} className="flex items-start gap-2">
              <span
                className="h-2 w-2 rounded-full mt-1.5 shrink-0"
                style={{ backgroundColor: s.color }}
              />
              <div className="flex-1 min-w-0">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-semibold text-slate-800">{s.label}</span>
                  <span className="text-xs font-semibold text-slate-700 tabular-nums whitespace-nowrap">
                    {s.count} ({s.pct.toFixed(1)}%)
                  </span>
                </div>
                <div className="text-[11px] text-slate-500 mt-0.5">{s.sub}</div>
              </div>
            </div>
          ))}
        </div>
      </div>

      <div className="flex items-center gap-1.5 text-[11px] text-slate-500 mt-4 pt-3 border-t border-slate-100">
        <span>Impact is based on engagement, retention lift and user outcomes.</span>
        <Info size={11} className="text-slate-400" />
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// AI Insights
// ─────────────────────────────────────────────────────────────────────────────

const AIInsightsCard: React.FC = () => {
  const [openInsightId, setOpenInsightId] = useState<string | null>(null);
  const navigate = useNavigate();

  return (
    <>
      <div className="bg-white rounded-xl border border-slate-200 p-5 flex flex-col">
        <CardTitleWithInfo
          title="AI Insights"
          subtitle="AI-powered analysis of patient behavior and opportunities"
          tooltip="Automatically generated insights from behavioral analysis. Each card flags an opportunity, attention area, risk, or interesting pattern detected in patient data."
        />

        <div className="space-y-2.5 mt-4 flex-1">
          {aiInsights.map((i) => {
            const Icon = i.icon;

            return (
              <div
                key={i.id}
                className="border border-slate-200 rounded-lg p-3 flex items-start gap-2.5 transition-colors hover:border-slate-300 hover:bg-slate-50/50 cursor-help">
                <div className={`h-8 w-8 rounded-lg ${i.iconBg} flex items-center justify-center shrink-0`}>
                  <Icon size={15} className={i.iconColor} />
                </div>
                <div className="flex-1 min-w-0">
                  <div className="flex items-start justify-between gap-2">
                    <span className="text-xs font-semibold text-slate-800 leading-snug">
                      {i.title}
                    </span>
                    <span
                      className={`text-[10px] font-semibold px-1.5 py-0.5 rounded ${i.badgeBg} ${i.badgeColor} whitespace-nowrap`}
                    >
                      {i.badge}
                    </span>
                  </div>
                  <p className="text-[11px] text-slate-500 mt-1 leading-relaxed">
                    {i.description}
                  </p>
                </div>
              </div>
            );
          })}
        </div>
        <button
        onClick={() => navigate("/insight")}
        className="mt-4 pt-3 border-t border-slate-100 text-xs font-semibold text-violet-600 hover:text-violet-700 flex items-center gap-1.5 group/link transition-colors"
      >
        View All Insights
        <ArrowRight size={12} className="transition-transform group-hover/link:translate-x-0.5" />
      </button>
      </div>
    </>
  );
};
// ─────────────────────────────────────────────────────────────────────────────
// Patient Journey Funnel — with stage hover tooltips
// ─────────────────────────────────────────────────────────────────────────────

const PatientJourneyFunnel: React.FC = () => {
  const [hoveredStage, setHoveredStage] = useState<number | null>(null);
  const funnelMax = 360;
  const funnelMin = 100;
  const stageHeight = 50;
  const stages = journeyFunnel.length;
  const navigate = useNavigate();

  const widthAt = (i: number, t: 0 | 1) => {
    const fracTop = i / stages;
    const fracBot = (i + 1) / stages;
    const frac = t === 0 ? fracTop : fracBot;
    return funnelMax - (funnelMax - funnelMin) * frac;
  };

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 flex flex-col">
      <CardTitleWithInfo
        title="Patient Journey Funnel"
        subtitle="Based on last 7 days"
        tooltip="Conversion funnel showing how patients progress through key actions. The drop-off between stages reveals where patients struggle most. Hover any stage to see drop-off vs the previous step."
      />

      <div className="mt-4 flex-1 flex items-center">
        <div className="grid grid-cols-[140px_1fr_auto_50px] gap-3 items-center w-full">
          {journeyFunnel.map((s, i) => {
            const topW = widthAt(i, 0);
            const botW = widthAt(i, 1);
            const cx = funnelMax / 2;
            const baseOpacity = 0.95 - i * 0.13;
            const isHovered = hoveredStage === i;
            const prev = i === 0 ? null : journeyFunnel[i - 1];
            const dropOff = prev ? ((prev.users - s.users) / prev.users) * 100 : null;

            return (
              <React.Fragment key={s.stage}>
                <div className="text-xs text-slate-700 font-medium text-right">{s.stage}</div>
                <div className="relative" style={{ height: stageHeight }}>
                  <svg
                    viewBox={`0 0 ${funnelMax} ${stageHeight}`}
                    className="w-full h-full"
                    preserveAspectRatio="none"
                    onClick={() => navigate("/journeys")}
                    onMouseEnter={() => setHoveredStage(i)}
                    onMouseLeave={() => setHoveredStage(null)}
                    style={{ cursor: "pointer" }}
                  >
                    <polygon
                      points={`
                        ${cx - topW / 2},0
                        ${cx + topW / 2},0
                        ${cx + botW / 2},${stageHeight}
                        ${cx - botW / 2},${stageHeight}
                      `}
                      fill="#10b981"
                      opacity={isHovered ? 1 : baseOpacity}
                      style={{ transition: "opacity 0.15s" }}
                    />
                  </svg>

                  {/* Stage tooltip */}
                  {isHovered && (
                    <div className="absolute z-50 pointer-events-none bg-slate-900 text-white text-[11px] px-3 py-2 rounded-lg shadow-xl whitespace-nowrap left-1/2 -translate-x-1/2 -top-2 -translate-y-full">
                      <div className="font-semibold mb-1">{s.stage}</div>
                      <div>Patients: <span className="font-semibold tabular-nums">{s.users.toLocaleString()}</span></div>
                      <div>Conversion: <span className="font-semibold">{s.pct.toFixed(1)}%</span></div>
                      {dropOff !== null && (
                        <div className="text-rose-300 mt-1">
                          Drop-off from prev: <span className="font-semibold">{dropOff.toFixed(1)}%</span>
                        </div>
                      )}
                    </div>
                  )}
                </div>
                <div className="text-sm font-semibold text-slate-900 tabular-nums">
                  {s.users.toLocaleString()}
                </div>
                <div className="text-xs text-slate-600 tabular-nums text-right">
                  {s.pct.toFixed(1)}%
                </div>
              </React.Fragment>
            );
          })}
        </div>
      </div>
       <button
        onClick={() => navigate("/journeys")}
        className="mt-4 pt-3 border-t border-slate-100 text-xs font-semibold text-violet-600 hover:text-violet-700 flex items-center gap-1.5 group/link transition-colors"
      >
        View full funnel analysis
        <ArrowRight size={12} className="transition-transform group-hover/link:translate-x-0.5" />
      </button>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Engagement Drivers — with bar hover tooltips
// ─────────────────────────────────────────────────────────────────────────────

const EngagementDriversCard: React.FC = () => {
  const maxLift = Math.max(...engagementDrivers.map((d) => d.lift));

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 flex flex-col">
      <CardTitleWithInfo
        title="Engagement Drivers"
        subtitle="Top factors correlated with higher patient engagement"
        tooltip="Behavioral signals that correlate with higher engagement. The lift multiplier (e.g., 2.6x) means patients with this behavior are that many times more likely to stay engaged. Hover any bar for the underlying calculation."
      />

      <div className="space-y-3.5 mt-4 flex-1">
        {engagementDrivers.map((d) => {
          const Icon = d.icon;
          const widthPct = (d.lift / maxLift) * 100;
          return (
            <div
              key={d.name}
              className="grid grid-cols-[20px_1fr_auto] items-center gap-2.5 group hover:bg-slate-50 rounded -mx-2 px-2 py-1 cursor-help"
              title={`${d.name}: Patients with this behavior are ${d.lift.toFixed(1)}x more likely to be engaged compared to the baseline cohort.`}
            >
              <Icon size={14} className="text-slate-400" />
              <div className="min-w-0">
                <div className="flex items-center justify-between gap-2 mb-1">
                  <span className="text-xs text-slate-700 truncate">{d.name}</span>
                </div>
                <div className="h-2 bg-slate-100 rounded-full overflow-hidden">
                  <div
                    className="h-full bg-green-500 rounded-full group-hover:bg-green-600 transition-colors"
                    style={{ width: `${widthPct}%` }}
                  />
                </div>
              </div>
              <span className="text-xs font-semibold text-slate-700 tabular-nums whitespace-nowrap">
                {d.lift.toFixed(1)}x
              </span>
            </div>
          );
        })}
      </div>

      <div className="mt-4 px-3 py-2.5 bg-violet-50 border border-violet-100 rounded-md text-xs text-slate-700 flex items-start gap-1.5">
        <Sparkles size={12} className="text-violet-500 mt-0.5 shrink-0" />
        <span>
          Patients with 3+ features used are <span className="font-semibold">1.9x more likely</span> to stay engaged
          and <span className="font-semibold">2.3x more likely</span> to return in 30 days.
        </span>
      </div>
    </div>
  );
};

export default ExecutiveDashboardPage;