import React from "react";
import {
  ChevronLeft,
  ChevronRight,
  Download,
  ArrowLeft,
  ArrowRight,
  UserCircle2,
  BrainCircuit,
  Smartphone,
  MessageCircle,
  Clock,
  Info,
  ChevronRight as ChevronRightIcon,
  CheckCircle2,
  XCircle,
  Search,
  HelpCircle as HelpIcon,
  TrendingDown,
  Activity,
  Calendar,
  Users as UsersIcon,
  Sparkles,
  Building2,
} from "lucide-react";
import { useNavigate } from "react-router-dom";

interface Props {
  dateRange?: { from: Date; to: Date };
}

// ─────────────────────────────────────────────────────────────────────────────
// MOCK DATA — replace with useUserDetail(userId) once the backend is ready.
// ─────────────────────────────────────────────────────────────────────────────

const user = {
  id: "U-1029381",
  cluster: "Cluster A: Early Inaction",
  clusterSub: "Low early engagement, no key action",
  modelPrediction: {
    band: "High Risk",
    score: 0.97,
    threshold: "Very High (≥ 0.9)",
  },
  outcome: "Likely to Drop Off",
  outcomeWindow: "Within next 30 days",
  lastActive: "Apr 6, 2026",
  daysSince: "7 days ago",
};

const recommendedActions = {
  id: "U-1029381",
  cluster: "Onboarding Nudge",
  clusterSub:
    "Encourage early activation with a personalised nudge to complete their first item.",
  primaryChannel: {
    band: "In-App Message",
    timing: "Immediately",
  },
  outcome: "Timing",
  outcomeWindow: "Immediately",
};

const journeyEvents = [
  {
    icon: UserCircle2,
    label: "Signed Up",
    date: "Apr 12, 2026",
    time: "10:14 AM",
    duration: "2m 15s",
    color: "bg-purple-500",
  },
  {
    icon: Smartphone,
    label: "Session 1",
    date: "Apr 12, 2026",
    time: "10:18 AM",
    duration: "1m 22s",
    color: "bg-blue-500",
  },
  {
    icon: Smartphone,
    label: "Session 2",
    date: "Apr 13, 2026",
    time: "3:42 PM",
    duration: "5m 03s",
    color: "bg-blue-500",
  },
  {
    icon: Smartphone,
    label: "Session 3",
    date: "Apr 15, 2026",
    time: "11:07 AM",
    duration: "7m 14s",
    color: "bg-blue-500",
  },
  {
    icon: XCircle,
    label: "No Key Action Completed",
    date: "",
    time: "",
    duration: "No conversion event detected",
    color: "bg-rose-500",
  },
];

const behaviourSignals = [
  {
    icon: XCircle,
    label: "No key action (Create First Item)",
    value: "Not completed",
    valueColor: "text-rose-600 bg-rose-50",
  },
  {
    icon: Search,
    label: "Explored core features",
    value: "Limited (2 features)",
    valueColor: "text-amber-700 bg-amber-50",
  },
  {
    icon: ArrowRight,
    label: "Returned after first session",
    value: "Yes (Day 2)",
    valueColor: "text-emerald-700 bg-emerald-50",
  },
  {
    icon: Activity,
    label: "Total sessions in first 7 days",
    value: "3",
    valueColor: "text-slate-700",
  },
  {
    icon: Clock,
    label: "Total time in product",
    value: "14m 32s",
    valueColor: "text-slate-700",
  },
  {
    icon: HelpIcon,
    label: "Used help / support",
    value: "No",
    valueColor: "text-slate-600",
  },
  {
    icon: TrendingDown,
    label: "Engagement trend",
    value: "Decreasing",
    valueColor: "text-rose-700 bg-rose-50",
  },
];

const dropoffTrigger = {
  headline: "No early activation",
  description:
    "This user did not complete the key activation action (Create First Item) in the first 3 sessions.",
  fact: "Users in this pattern have a 4.2x higher drop-off rate.",
};

const actualOutcome = {
  status: "Dropped Off",
  detail: "No return for 7 days",
  lastActive: "Apr 6, 2026",
  prediction: "Predicted drop-off window: By Apr 30, 2026",
};

const modelExplanation = {
  riskScore: 0.97,
  percentile: "Top 3%",
  riskBand: "Very High",
  factors: [
    {
      label: "No key action in first 3 sessions",
      impact: 0.42,
      direction: "increase",
    },
    { label: "Low feature exploration", impact: 0.31, direction: "increase" },
    { label: "Short total session time", impact: 0.18, direction: "increase" },
    { label: "No help / support used", impact: 0.11, direction: "increase" },
    {
      label: "Long gap after last session",
      impact: 0.1,
      direction: "increase",
    },
    {
      label: "Returned after first session",
      impact: 0.08,
      direction: "decrease",
    },
    { label: "Used search", impact: 0.07, direction: "decrease" },
  ],
  meta: {
    model: "LightGBM v2.3",
    trained: "Apr 28, 2026",
    target: "Drop-Off in next 30 days",
    auc: "0.86",
  },
};

const atAGlance = [
  {
    icon: UserCircle2,
    label: "Signed up",
    value: "Apr 12, 2026",
    sub: "(26 days ago)",
  },
  { icon: Activity, label: "Sessions", value: "3", sub: "" },
  { icon: Clock, label: "Total Time", value: "14m 32s", sub: "" },
  { icon: Smartphone, label: "Platform", value: "iOS App", sub: "" },
  { icon: Sparkles, label: "Channel", value: "SMS Sign-up", sub: "" },
  {
    icon: Building2,
    label: "Location",
    value: "Jeddah, Saudi Arabia",
    sub: "",
  },
];

const recommendedAction = {
  badge: "Onboarding Nudge",
  description:
    "Encourage early activation with a personalised nudge to complete their first item.",
  channel: "In-App Message",
  timing: "Immediately",
};

// ─────────────────────────────────────────────────────────────────────────────

const UserDetailPage: React.FC<Props> = () => {
  const navigate = useNavigate();

  return (
    <div className="space-y-5">
      {/* ── Breadcrumb + top actions ──────────────────────────────────── */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <nav className="text-xs text-slate-500 flex items-center gap-1.5">
          <span>Drop-Off Analysis</span>
          <ChevronRight size={12} className="text-slate-400" />
          <span>High Risk Users</span>
          <ChevronRight size={12} className="text-slate-400" />
          <span>User List</span>
          <ChevronRight size={12} className="text-slate-400" />
          <span className="text-slate-700">User Detail</span>
        </nav>
        <div className="flex items-center gap-2">
          <button
            onClick={() => navigate("/users")}
            className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700"
          >
            <ArrowLeft size={13} className="text-slate-500" />
            Back to User List
          </button>
          <div className="flex items-center rounded-lg border border-slate-200 bg-white overflow-hidden">
            <button className="flex items-center gap-1 px-2.5 py-1.5 hover:bg-slate-50 text-xs font-medium text-slate-700 border-r border-slate-200">
              <ChevronLeft size={13} /> Prev
            </button>
            <button className="flex items-center gap-1 px-2.5 py-1.5 hover:bg-slate-50 text-xs font-medium text-slate-700">
              Next <ChevronRight size={13} />
            </button>
          </div>
          <button className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700">
            <Download size={13} className="text-slate-500" />
            Export
          </button>
        </div>
      </div>

      {/* ── Hero summary card ─────────────────────────────────────────── */}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        {/* User Summary card */}
        <div className="bg-white rounded-xl border border-slate-200 p-5">
          {/* Top row — horizontal info strip */}
          <div className="flex items-start gap-6 flex-wrap pb-5 border-b border-slate-100">
            <div className="flex items-center gap-3 shrink-0">
              <div className="h-12 w-12 rounded-full bg-purple-100 flex items-center justify-center">
                <UserCircle2 size={22} className="text-purple-600" />
              </div>
              <div>
                <div className="text-[11px] text-slate-500">User ID</div>
                <div className="text-base font-semibold text-slate-900 tabular-nums">
                  {user.id}
                </div>
              </div>
            </div>

            <div className="shrink-0">
              <div className="text-[11px] text-slate-500">
                Cluster Membership
              </div>
              <div className="mt-1 inline-flex items-center px-2 py-0.5 rounded-md bg-purple-50 text-purple-700 text-xs font-semibold">
                {user.cluster}
              </div>
              <div className="text-[11px] text-slate-500 mt-1.5 max-w-[220px]">
                {user.clusterSub}
              </div>
            </div>

            <div className="shrink-0">
              <div className="text-[11px] text-slate-500">
                Model Prediction (LightGBM v2.3)
              </div>
              <div className="flex items-center gap-3 mt-1">
                <span className="inline-flex items-center px-2 py-0.5 rounded-md bg-rose-50 text-rose-700 text-xs font-semibold">
                  {user.modelPrediction.band}
                </span>
                <span className="text-2xl font-bold text-slate-900 tabular-nums">
                  {user.modelPrediction.score.toFixed(2)}
                </span>
              </div>
              <div className="text-[11px] text-rose-600 mt-1.5">
                {user.modelPrediction.threshold}
              </div>
            </div>

            <div className="shrink-0">
              <div className="text-[11px] text-slate-500">
                Predicted Outcome
              </div>
              <div className="flex items-center gap-1.5 mt-1">
                <span className="h-2 w-2 rounded-full bg-rose-500" />
                <span className="text-sm font-semibold text-slate-900">
                  {user.outcome}
                </span>
              </div>
              <div className="text-[11px] text-slate-500 mt-1.5">
                {user.outcomeWindow}
              </div>
            </div>

            <div className="shrink-0">
              <div className="text-[11px] text-slate-500">Last Active</div>
              <div className="text-sm font-semibold text-slate-900 mt-1">
                {user.lastActive}
              </div>
              <div className="text-[11px] text-slate-500 mt-1.5">
                {user.daysSince}
              </div>
            </div>
          </div>

          {/* Bottom — At a Glance, 6 columns on large screens */}
          <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4 pt-5">
            {atAGlance.map((g) => {
              const Icon = g.icon;
              return (
                <div key={g.label} className="flex items-start gap-2">
                  <Icon size={14} className="text-slate-400 shrink-0 mt-0.5" />
                  <div className="min-w-0 w-full">
                    <div className="text-[11px] text-slate-500 truncate">
                      {g.label}
                    </div>
                    <div className="text-xs font-medium text-slate-800 mt-0.5 truncate">
                      {g.value}
                    </div>
                    {g.sub && (
                      <div className="text-[10px] text-slate-500 truncate">
                        {g.sub}
                      </div>
                    )}
                  </div>
                </div>
              );
            })}
          </div>
        </div>

        {/* Recommended Action */}
        <div className="bg-white rounded-xl border border-slate-200 p-5">
          {/* Header — own row */}
          <div className="flex items-center gap-3 pb-4 border-b border-slate-100">
            <div className="h-12 w-12 rounded-full bg-purple-100 flex items-center justify-center shrink-0">
              <BrainCircuit size={22} className="text-purple-600" />
            </div>
            <div className="text-base font-semibold text-slate-900">
              Recommended Action
            </div>
          </div>
          {/* Body — all in one horizontal row */}
          <div className="pt-4 flex items-start gap-6 flex-wrap">
            {/* Best next action block */}
            <div className="shrink-0">
              <div className="text-[11px] text-slate-500">
                Best next action for this user
              </div>
              <div className="mt-1.5 inline-flex items-center px-2.5 py-1 rounded-md bg-purple-50 text-purple-700 text-sm font-semibold">
                {recommendedActions.cluster}
              </div>
              <div className="text-xs text-slate-600 mt-2 leading-relaxed max-w-xs">
                {recommendedActions.clusterSub}
              </div>
            </div>

            {/* Primary Channel */}
            <div className="shrink-0">
              <div className="text-[11px] text-slate-500">Primary Channel</div>
              <span className="mt-1.5 inline-flex items-center px-2 py-0.5 rounded-md bg-rose-50 text-rose-700 text-xs font-semibold">
                {recommendedActions.primaryChannel.band}
              </span>
            </div>

            {/* Timing */}
            <div className="shrink-0">
              <div className="text-[11px] text-slate-500">Timing</div>
              <div className="text-sm font-semibold text-slate-900 mt-1">
                {recommendedActions.primaryChannel.timing}
              </div>
              <div className="text-[11px] text-slate-500 mt-0.5">
                {user.daysSince}
              </div>
            </div>

            {/* CTA — pushed to far right */}
            <div className="ml-auto shrink-0">
              <button className="px-4 py-2 rounded-lg border border-purple-200 bg-white hover:bg-purple-50 text-sm font-medium text-purple-700">
                View Other Actions
              </button>
            </div>
          </div>
        </div>
      </div>
      {/* ── Main 3-column grid ────────────────────────────────────────── */}
      <div className="grid grid-cols-1 xl:grid-cols-2 gap-5 items-start">
        {/* Left column */}
        <div className="space-y-5">
          <JourneyTimeline />
          <BehaviourSignalsCard />
          <DropoffTriggerCard />
        </div>

        {/* Right column */}
        <div className="space-y-5">
          <ActualOutcomeCard />
          <ModelExplanationCard />
        </div>
      </div>

      {/* ── Context footer ───────────────────────────────────────────── */}
      <div className="bg-slate-50 border border-slate-200 rounded-xl p-4 flex items-start justify-between flex-wrap gap-3">
        <div>
          <div className="text-xs font-semibold text-slate-700">Context</div>
          <div className="text-[11px] text-slate-600 mt-0.5">
            This user belongs to Cluster A (Early Inaction) and is in the High
            Risk segment based on the Drop-Off Risk model (LightGBM v2.3).
          </div>
        </div>
        <div className="flex items-center gap-4">
          <div className="text-[11px] text-slate-600 flex items-center gap-1.5">
            <UsersIcon size={12} className="text-slate-400" />
            Selected from: High Risk Users (Model)
            <Info size={11} className="text-slate-400" />
          </div>
          <button className="text-xs text-purple-600 hover:text-purple-700 font-medium flex items-center gap-1">
            <UsersIcon size={12} /> View Similar Users{" "}
            <ChevronRight size={12} />
          </button>
        </div>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Sub-components
// ─────────────────────────────────────────────────────────────────────────────

const JourneyTimeline: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-5">
    <h3 className="text-sm font-semibold text-slate-900">
      1. Journey Timeline
    </h3>
    <p className="text-xs text-slate-500 mt-0.5">
      Key events in the user's journey
    </p>

    <div className="relative mt-6">
      {/* Connecting line */}
      <div className="absolute top-5 left-5 right-5 h-0.5 bg-slate-200" />
      <div className="relative grid grid-cols-5 gap-2">
        {journeyEvents.map((e) => {
          const Icon = e.icon;
          return (
            <div
              key={e.label}
              className="flex flex-col items-center text-center"
            >
              <div
                className={`h-10 w-10 rounded-full ${e.color} flex items-center justify-center shadow-sm relative z-10`}
              >
                <Icon size={16} className="text-white" />
              </div>
              <div className="text-[11px] font-semibold text-slate-800 mt-2 leading-tight">
                {e.label}
              </div>
              {e.date && (
                <div className="text-[10px] text-slate-500 mt-0.5">
                  {e.date}
                </div>
              )}
              {e.time && (
                <div className="text-[10px] text-slate-500">{e.time}</div>
              )}
              <div className="text-[10px] text-slate-400 mt-0.5">
                {e.duration}
              </div>
            </div>
          );
        })}
      </div>
    </div>

    <div className="mt-5 px-3 py-2 bg-slate-50 border border-slate-100 rounded-md text-[11px] text-slate-600 flex items-start gap-1.5">
      <Info size={11} className="text-slate-400 mt-0.5 shrink-0" />
      This user did not complete the key activation action (Create First Item)
      in the first 3 sessions.
    </div>
  </div>
);

const BehaviourSignalsCard: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-5">
    <h3 className="text-sm font-semibold text-slate-900">
      2. Behaviour Signals
    </h3>
    <p className="text-xs text-slate-500 mt-0.5">
      Top behavioural characteristics for this user
    </p>

    <div className="mt-4 divide-y divide-slate-100">
      {behaviourSignals.map((s) => {
        const Icon = s.icon;
        const isPill = s.valueColor.includes("bg-");
        return (
          <div
            key={s.label}
            className="flex items-center justify-between py-2.5 gap-3"
          >
            <div className="flex items-center gap-2.5 min-w-0">
              <Icon size={14} className="text-slate-400 shrink-0" />
              <span className="text-xs text-slate-700">{s.label}</span>
            </div>
            <span
              className={`text-[11px] font-medium tabular-nums whitespace-nowrap ${
                isPill ? `px-2 py-0.5 rounded-md ${s.valueColor}` : s.valueColor
              }`}
            >
              {s.value}
            </span>
          </div>
        );
      })}
    </div>
  </div>
);

const DropoffTriggerCard: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-5">
    <h3 className="text-sm font-semibold text-slate-900">
      3. Drop-Off Trigger
    </h3>
    <p className="text-xs text-slate-500 mt-0.5">
      Most likely trigger for drop-off
    </p>

    <div className="mt-4 bg-rose-50 border border-rose-200 rounded-lg p-4">
      <div className="flex items-center gap-2">
        <XCircle size={14} className="text-rose-600 shrink-0" />
        <span className="text-sm font-semibold text-rose-700">
          {dropoffTrigger.headline}
        </span>
      </div>
      <p className="text-xs text-slate-700 mt-2">
        {dropoffTrigger.description}
      </p>
      <p className="text-xs text-slate-700 mt-2">{dropoffTrigger.fact}</p>
    </div>
  </div>
);

const ActualOutcomeCard: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-5">
    <h3 className="text-sm font-semibold text-slate-900">
      4. Outcome (Actual)
    </h3>
    <p className="text-xs text-slate-500 mt-0.5">
      What happened after last active
    </p>

    <div className="mt-4 space-y-2">
      <div className="flex items-center gap-2">
        <span className="h-2 w-2 rounded-full bg-rose-500" />
        <span className="text-sm font-semibold text-rose-600">
          {actualOutcome.status}
        </span>
      </div>
      <div className="text-xs text-slate-600">{actualOutcome.detail}</div>
      <div className="text-xs text-slate-600">
        Last active: {actualOutcome.lastActive}
      </div>
      <div className="text-xs text-slate-600">{actualOutcome.prediction}</div>
    </div>
  </div>
);

const ModelExplanationCard: React.FC = () => {
  const maxImpact = Math.max(...modelExplanation.factors.map((f) => f.impact));

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-base font-semibold text-slate-900">
        5. Model Explanation{" "}
        <span className="text-sm font-normal text-slate-500">
          (LightGBM + SHAP)
        </span>
      </h3>
      <p className="text-sm text-slate-500 mt-1">
        Why the model predicts this user is high risk
      </p>

      {/* Score row */}
      <div className="grid grid-cols-3 gap-3 mt-5">
        <div>
          <div className="text-xs text-slate-500">Risk Score</div>
          <div className="text-3xl font-bold text-rose-600 tabular-nums mt-1">
            {modelExplanation.riskScore.toFixed(2)}
          </div>
        </div>
        <div>
          <div className="text-xs text-slate-500">Percentile</div>
          <div className="text-3xl font-bold text-slate-900 mt-1">
            {modelExplanation.percentile}
          </div>
        </div>
        <div>
          <div className="text-xs text-slate-500">Risk Band</div>
          <div className="text-xl font-bold text-rose-600 mt-1.5">
            {modelExplanation.riskBand}
          </div>
        </div>
      </div>

      {/* Factors */}
      <div className="mt-6">
        <div className="flex items-center justify-between text-xs font-medium text-slate-500 mb-3">
          <span>Top factors driving this prediction</span>
          <span>Impact (SHAP)</span>
        </div>
        <div className="space-y-2.5">
          {modelExplanation.factors.map((f) => {
            const widthPct = (f.impact / maxImpact) * 100;
            const isIncrease = f.direction === "increase";
            return (
              <div
                key={f.label}
                className="grid grid-cols-12 items-center gap-3"
              >
                <span className="col-span-6 text-sm text-slate-700 truncate">
                  {f.label}
                </span>
                <div className="col-span-5 h-2.5 bg-slate-100 rounded-full overflow-hidden">
                  <div
                    className={`h-full rounded-full ${isIncrease ? "bg-rose-500" : "bg-emerald-500"}`}
                    style={{ width: `${widthPct}%` }}
                  />
                </div>
                <span
                  className={`col-span-1 text-right text-sm font-semibold tabular-nums ${
                    isIncrease ? "text-rose-600" : "text-emerald-600"
                  }`}
                >
                  {isIncrease ? "+" : "-"}
                  {f.impact.toFixed(2)}
                </span>
              </div>
            );
          })}
        </div>
        <div className="flex items-center justify-between text-xs mt-4">
          <span className="text-emerald-600 font-medium">Decreases risk</span>
          <span className="text-rose-600 font-medium">Increases risk</span>
        </div>
      </div>

      {/* Model meta */}
      <div className="mt-6 pt-5 border-t border-slate-100 grid grid-cols-3 gap-4">
        <div>
          <div className="text-xs text-slate-500">Model</div>
          <div className="text-sm font-semibold text-slate-900 mt-1">
            {modelExplanation.meta.model}
          </div>
          <div className="text-xs text-slate-500 mt-0.5">
            Trained: {modelExplanation.meta.trained}
          </div>
        </div>
        <div>
          <div className="text-xs text-slate-500">Target</div>
          <div className="text-sm font-semibold text-slate-900 mt-1">
            {modelExplanation.meta.target}
          </div>
        </div>
        <div>
          <div className="text-xs text-slate-500">AUC-ROC</div>
          <div className="text-sm font-semibold text-slate-900 mt-1">
            {modelExplanation.meta.auc}
          </div>
        </div>
      </div>

      <button className="mt-4 text-sm font-medium text-purple-600 hover:text-purple-700 flex items-center gap-1">
        View Model Card <ArrowRight size={14} />
      </button>
    </div>
  );
};

const AtAGlanceCard: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-4">
    <h3 className="text-sm font-semibold text-slate-900 mb-3">At a Glance</h3>
    <div className="space-y-3">
      {atAGlance.map((g) => {
        const Icon = g.icon;
        return (
          <div key={g.label} className="flex items-start gap-2.5">
            <Icon size={14} className="text-slate-400 mt-0.5 shrink-0" />
            <div className="flex-1 min-w-0">
              <div className="text-[11px] text-slate-500">{g.label}</div>
              <div className="text-xs font-medium text-slate-800 mt-0.5">
                {g.value}
              </div>
              {g.sub && (
                <div className="text-[10px] text-slate-500">{g.sub}</div>
              )}
            </div>
          </div>
        );
      })}
    </div>
  </div>
);

const RecommendedActionCard: React.FC = () => (
  <div className="bg-white rounded-xl border border-slate-200 p-4">
    <h3 className="text-sm font-semibold text-slate-900">
      6. Recommended Action
    </h3>
    <p className="text-[11px] text-slate-500 mt-0.5">
      Best next action for this user
    </p>

    <div className="mt-3 bg-purple-50 border border-purple-200 rounded-lg p-3 flex items-center justify-center">
      <span className="text-sm font-semibold text-purple-700">
        {recommendedAction.badge}
      </span>
    </div>

    <p className="text-xs text-slate-600 mt-3 leading-relaxed">
      {recommendedAction.description}
    </p>

    <div className="mt-4 space-y-2 text-xs">
      <div>
        <div className="text-[11px] text-slate-500">Primary Channel</div>
        <div className="flex items-center gap-1.5 mt-0.5">
          <MessageCircle size={12} className="text-slate-400" />
          <span className="text-slate-800">{recommendedAction.channel}</span>
        </div>
      </div>
      <div>
        <div className="text-[11px] text-slate-500">Timing</div>
        <div className="flex items-center gap-1.5 mt-0.5">
          <Clock size={12} className="text-slate-400" />
          <span className="text-slate-800">{recommendedAction.timing}</span>
        </div>
      </div>
    </div>

    <button className="w-full mt-4 px-3 py-2 rounded-lg border border-purple-200 bg-white hover:bg-purple-50 text-xs font-medium text-purple-700">
      View Other Actions
    </button>
  </div>
);

export default UserDetailPage;
