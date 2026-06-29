import React, { useEffect, useMemo, useRef, useState } from "react";
import { useNavigate } from "react-router-dom";

import {
  Activity,
  AlertTriangle,
  ArrowRight,
  Bell,
  CalendarCheck,
  Check,
  ChevronDown,
  HelpCircle,
  Layers,
  MessageSquare,
  Pill,
  RotateCcw,
  Sparkles,
  SlidersHorizontal,
  Target,
  TrendingDown,
  Users,
  X,
} from "lucide-react";

// ─────────────────────────────────────────────────────────────────────────────
// CHRONIC CONDITIONS IMPACT ANALYSIS — Malafi Behavioral Analytics
// Unified filter bar (conditions + segmentation) with one Apply.
// Top Insights + Recommended Actions recompute from the selected cohort.
// ─────────────────────────────────────────────────────────────────────────────

interface Condition {
  name: string;
  snomed: string;
  icd: string;
  patients: number;
  pct: number;
  baseMissed: number;
  engagement: number;
  refill: number;
  follow: number;
  isAll?: boolean;
}

interface Journey {
  key: string;
  name: string;
  share: number;
  missedFactor: number;
  gap: number;
  refillBoost: number;
  signal: string;
}

interface SegmentDef {
  key: string;
  label: string;
  options: string[];
  multi?: boolean;
}

interface SegmentAdjustment {
  patients: number;
  engagement: number;
  refill: number;
  follow: number;
  missed: number;
}

type Severity = "HIGH" | "MEDIUM" | "LOW";
type ConditionMode = "any" | "select";

interface DynamicItem {
  title: string;
  description: string;
  severity: Severity;
  icon: React.ComponentType<{ size?: number; className?: string }>;
  iconBg: string;
  iconColor: string;
}

// ─── Data ───────────────────────────────────────────────────────────────────

const ORIGINAL_POPULATION = 56842;
const CHRONIC_RATE = 0.17;
const REFILL_TARGET = 80;

const conditions: Condition[] = [
  { name: "Obesity", snomed: "414916001", icd: "E66.9", patients: 2029, pct: 21.0, baseMissed: 21, engagement: 66, refill: 62, follow: 70 },
  { name: "Hypertension", snomed: "38341003", icd: "I10", patients: 1836, pct: 19.0, baseMissed: 20, engagement: 68, refill: 69, follow: 71 },
  { name: "Diabetes Type 2", snomed: "44054006", icd: "E11.9", patients: 1546, pct: 16.0, baseMissed: 24, engagement: 72, refill: 68, follow: 78 },
  { name: "High Cholesterol", snomed: "13644009", icd: "E78.00", patients: 1353, pct: 14.0, baseMissed: 18, engagement: 64, refill: 66, follow: 68 },
  { name: "Heart Disease", snomed: "53741008", icd: "I25.10", patients: 870, pct: 9.0, baseMissed: 22, engagement: 70, refill: 71, follow: 74 },
  { name: "Arthritis", snomed: "39621005", icd: "M19.90", patients: 773, pct: 8.0, baseMissed: 19, engagement: 59, refill: 58, follow: 63 },
  { name: "Depression", snomed: "370143000", icd: "F32.9", patients: 676, pct: 7.0, baseMissed: 28, engagement: 61, refill: 55, follow: 60 },
  { name: "Asthma", snomed: "195967001", icd: "J45.909", patients: 580, pct: 6.0, baseMissed: 20, engagement: 67, refill: 64, follow: 69 },
  { name: "Chronic Kidney Disease", snomed: "431855005", icd: "N18.9", patients: 387, pct: 4.0, baseMissed: 23, engagement: 63, refill: 61, follow: 66 },
  { name: "COPD", snomed: "13645005", icd: "J44.9", patients: 290, pct: 3.0, baseMissed: 25, engagement: 58, refill: 57, follow: 62 },
];

// Derive the total from the dataset so the Patients KPI always matches the
// sum of the conditions list (10,340), not a separate population formula.
const TOTAL_POPULATION = conditions.reduce((sum, c) => sum + c.patients, 0);

const journeys: Journey[] = [
  { key: "no", name: "No Engagement", share: 0.18, missedFactor: 1.00, gap: 22, refillBoost: -6, signal: "At risk" },
  { key: "notify", name: "Notifications Only", share: 0.23, missedFactor: 0.80, gap: 39, refillBoost: 3, signal: "Awareness improving" },
  { key: "msg", name: "Messaging + Notifications", share: 0.25, missedFactor: 0.60, gap: 56, refillBoost: 12, signal: "Behavior improving" },
  { key: "sched", name: "Scheduling + Follow-up", share: 0.19, missedFactor: 0.52, gap: 63, refillBoost: 15, signal: "Care continuity" },
  { key: "full", name: "Full Journey", share: 0.15, missedFactor: 0.38, gap: 74, refillBoost: 21, signal: "Best outcome" },
];

const CARE_GAP_CLOSE_RATE = 0.31;

const featureImpact: Record<string, number[]> = {
  Notifications: [82, 55, 48, 62],
  "Secure Messaging": [64, 78, 58, 74],
  Scheduling: [72, 84, 52, 81],
  "Follow-up Messaging": [58, 75, 65, 86],
  "Prescription Refill": [54, 42, 89, 66],
  Telehealth: [61, 69, 71, 72],
};

const featureColors: Record<string, string> = {
  Notifications: "#3b82f6",
  "Secure Messaging": "#a855f7",
  Scheduling: "#10b981",
  "Follow-up Messaging": "#f59e0b",
  "Prescription Refill": "#ef4444",
  Telehealth: "#06b6d4",
};

const signalColors: Record<string, string> = {
  "At risk": "bg-rose-50 text-rose-700",
  "Awareness improving": "bg-amber-50 text-amber-700",
  "Behavior improving": "bg-blue-50 text-blue-700",
  "Care continuity": "bg-emerald-50 text-emerald-700",
  "Best outcome": "bg-teal-50 text-teal-700",
};

const severityStyles: Record<Severity, { bg: string; text: string }> = {
  HIGH: { bg: "bg-rose-50", text: "text-rose-600" },
  MEDIUM: { bg: "bg-amber-50", text: "text-amber-700" },
  LOW: { bg: "bg-slate-100", text: "text-slate-600" },
};

const fmt = new Intl.NumberFormat("en-US");

// ─── Widget tooltip text ─────────────────────────────────────────────────────

const tooltips = {
  filterConditions:
    "Choose 'Any Chronic Condition' to view all chronic patients, or 'Select Chronic Condition' to pick specific conditions. Ticking a checkbox automatically switches to 'Select' mode.",
  filterSegments:
    "Narrow the cohort by patient attributes (age, sex, region, time period). Age Band is multi-select; all other segments are single-select. Changes apply only when you click Apply.",
  kpiPatients:
    "Total patients in the currently selected condition + segment cohort. This is the denominator for every other metric on the page.",
  kpiEngagement:
    "Composite digital engagement score (logins, feature use, messaging) for the selected cohort. Higher means more active patients.",
  kpiMissed:
    "Missed appointment rate after digital journey adoption. The delta shows the reduction versus the no-engagement baseline for this cohort.",
  kpiCareGaps:
    "Number of overdue labs, screenings and visits closed via digital outreach (≈31% of identified gaps in the selected cohort).",
  kpiRefill:
    "Share of prescription refills completed on time. The 80% line is the recommended adherence benchmark; below it is a target gap.",
  kpiFollow:
    "Share of patients completing recommended post-visit or chronic-care follow-up within the target window.",
  journeyImpact:
    "Source for Full-Journey Reduction insight. Each bar is the missed-appointment rate at one engagement tier. Reduction = (No Engagement − Full Journey) ÷ No Engagement × 100. The teal bar (Full Journey) is the best outcome.",
  careGapFunnel:
    "Source for Care-Gap Closure Rate insight. Shows how many patients move from gap-identified to fully closed. Closure rate = Care Gap Closed ÷ Care Gap Identified × 100.",
  recommendedActions:
    "Operational next-best-actions generated from the selected cohort's journey behaviour. HIGH severity items should be prioritised. Updates as you change conditions and segments.",
  featureRadar:
    "Each polygon shows how one feature performs across four outcome axes (Engagement, Missed Appt, Refill, Follow-up). A larger polygon means broader positive impact.",
  journeyDrill:
    "Per-journey breakdown for the selected cohort: engaged patient share, missed-appt rate, gap-closure %, refill %, and the outcome signal. Click 'Full Journey' to open the patient journey page.",
  topConditions:
    "The 10 most common chronic conditions in the population with SNOMED CT and ICD-10 codes, patient counts and cohort share.",
  topInsights:
    "AI-generated findings recomputed from the selected cohort. Percentages are derived live from the Journey Impact chart, Care Gap Funnel and Refill KPI; continuity-risk multipliers are inferred from predictive segmentation.",
};

// ─── Segment definitions ────────────────────────────────────────────────────

const segmentDefs: SegmentDef[] = [
  { key: "age", label: "Age Band", options: ["18–34", "35–49", "50–64", "65+"], multi: true },
  { key: "sex", label: "Sex", options: ["All", "Female", "Male"] },
  { key: "region", label: "Region", options: ["All", "Central", "Western", "Eastern"] },
  { key: "period", label: "Time Period", options: ["Last 30 days", "Last 90 days", "Last 12 months", "All time"] },
];

const segmentMultipliers: Record<string, Record<string, SegmentAdjustment>> = {
  age: {
    "18–34": { patients: 0.12, engagement: +8, refill: -4, follow: -2, missed: 1.10 },
    "35–49": { patients: 0.24, engagement: +5, refill: +1, follow: +1, missed: 0.95 },
    "50–64": { patients: 0.36, engagement: +2, refill: +3, follow: +4, missed: 0.90 },
    "65+": { patients: 0.28, engagement: -6, refill: +6, follow: +5, missed: 1.05 },
  },
  sex: {
    Female: { patients: 0.54, engagement: +3, refill: +2, follow: +3, missed: 0.93 },
    Male: { patients: 0.46, engagement: -3, refill: -2, follow: -3, missed: 1.08 },
  },
  risk: {
    Low: { patients: 0.42, engagement: +4, refill: +5, follow: +6, missed: 0.78 },
    Medium: { patients: 0.38, engagement: 0, refill: 0, follow: 0, missed: 1.00 },
    High: { patients: 0.20, engagement: -8, refill: -6, follow: -8, missed: 1.45 },
  },
  engagement: {
    "Highly Engaged": { patients: 0.30, engagement: +24, refill: +14, follow: +18, missed: 0.42 },
    "Moderately Engaged": { patients: 0.28, engagement: +8, refill: +5, follow: +6, missed: 0.72 },
    "Low Engaged": { patients: 0.25, engagement: -10, refill: -6, follow: -8, missed: 1.15 },
    "Not Engaged": { patients: 0.17, engagement: -28, refill: -18, follow: -20, missed: 1.55 },
  },
  region: {
    Central: { patients: 0.34, engagement: +2, refill: +1, follow: +2, missed: 0.95 },
    Western: { patients: 0.28, engagement: +1, refill: +1, follow: +1, missed: 0.98 },
    Eastern: { patients: 0.18, engagement: 0, refill: 0, follow: 0, missed: 1.00 },
    Northern: { patients: 0.10, engagement: -3, refill: -2, follow: -3, missed: 1.08 },
    Southern: { patients: 0.10, engagement: -4, refill: -3, follow: -3, missed: 1.10 },
  },
  period: {
    "Last 30 days": { patients: 0.55, engagement: +1, refill: +1, follow: +1, missed: 0.98 },
    "Last 90 days": { patients: 1.00, engagement: 0, refill: 0, follow: 0, missed: 1.00 },
    "Last 12 months": { patients: 1.00, engagement: -1, refill: -1, follow: -1, missed: 1.02 },
    "All time": { patients: 1.00, engagement: -2, refill: -2, follow: -2, missed: 1.05 },
  },
};

const DEFAULT_SEGMENTS: Record<string, string | string[]> = {
  age: [],
  sex: "All",
  risk: "All",
  engagement: "All",
  region: "All",
  period: "Last 90 days",
};

const isSegmentDefault = (key: string, value: string | string[]) => {
  const def = DEFAULT_SEGMENTS[key];
  if (Array.isArray(def) && Array.isArray(value)) {
    return value.length === 0;
  }
  return value === def;
};

// ─── Build "All Chronic Conditions" aggregate ───────────────────────────────

const buildAllConditions = (): Condition => {
  const weightedAvg = (key: keyof Condition) =>
    +(
      conditions.reduce((sum, c) => sum + (c[key] as number) * c.patients, 0) /
      TOTAL_POPULATION
    ).toFixed(1);
  const weightedRound = (key: keyof Condition) =>
    Math.round(
      conditions.reduce((sum, c) => sum + (c[key] as number) * c.patients, 0) /
      TOTAL_POPULATION
    );
  return {
    name: "Any Chronic Condition",
    snomed: "Multiple",
    icd: "Multiple",
    patients: TOTAL_POPULATION,
    pct: 100.0,
    baseMissed: weightedAvg("baseMissed"),
    engagement: weightedRound("engagement"),
    refill: weightedRound("refill"),
    follow: weightedRound("follow"),
    isAll: true,
  };
};

const allConditions = buildAllConditions();

// ─────────────────────────────────────────────────────────────────────────────
// Reusable: card title with hover-explainer
// ─────────────────────────────────────────────────────────────────────────────

const CardTitleWithInfo: React.FC<{
  title: string;
  subtitle?: string;
  tooltip: string;
  icon?: React.ReactNode;
  iconBg?: string;
}> = ({ title, subtitle, tooltip, icon, iconBg }) => (
  <div className="flex items-start gap-2 mb-4">
    {icon && (
      <div className={`h-8 w-8 rounded-lg ${iconBg ?? "bg-slate-50"} flex items-center justify-center shrink-0`}>
        {icon}
      </div>
    )}
    <div className="flex-1">
      <h3 className="text-sm font-semibold text-slate-900 flex items-center gap-1.5">
        {title}
        <span className="group relative inline-flex">
          <HelpCircle size={12} className="text-slate-400 hover:text-slate-600 cursor-help" />
          <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 top-full mt-1.5 z-50 w-72 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
            {tooltip}
            <span className="absolute -top-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
          </span>
        </span>
      </h3>
      {subtitle && <p className="text-[11px] text-slate-500 mt-0.5 leading-relaxed">{subtitle}</p>}
    </div>
  </div>
);

// ─────────────────────────────────────────────────────────────────────────────

const ChronicConditionsPage: React.FC = () => {
  const navigate = useNavigate();

  const ALL_CONDITION_NAMES = conditions.map((c) => c.name);

  // ── Applied state — drives KPIs/charts (only changes on Apply) ─────────────
  // Default: "any" mode → page renders with all-chronic cohort.
  const [appliedMode, setAppliedMode] = useState<ConditionMode>("any");
  const [appliedConditions, setAppliedConditions] = useState<string[]>([]);
  const [appliedSegments, setAppliedSegments] = useState<Record<string, string | string[]>>(DEFAULT_SEGMENTS);

  // ── Draft state — pending edits in the filter panel ────────────────────────
  const [draftMode, setDraftMode] = useState<ConditionMode>("any");
  const [draftConditions, setDraftConditions] = useState<string[]>([]);
  const [draftSegments, setDraftSegments] = useState<Record<string, string | string[]>>(DEFAULT_SEGMENTS);

  const [conditionsOpen, setConditionsOpen] = useState(false);
  const [segmentsOpen, setSegmentsOpen] = useState(false);
  const [selectedJourney, setSelectedJourney] = useState<string>("full");

  const conditionsRef = useRef<HTMLDivElement>(null);
  const segmentsRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const onClickOutside = (e: MouseEvent) => {
      if (conditionsRef.current && !conditionsRef.current.contains(e.target as Node)) setConditionsOpen(false);
      if (segmentsRef.current && !segmentsRef.current.contains(e.target as Node)) setSegmentsOpen(false);
    };
    document.addEventListener("mousedown", onClickOutside);
    return () => document.removeEventListener("mousedown", onClickOutside);
  }, []);

  // ── Diff detection ─────────────────────────────────────────────────────────
  const conditionsChanged =
    draftMode !== appliedMode ||
    draftConditions.length !== appliedConditions.length ||
    draftConditions.some((n) => !appliedConditions.includes(n));

  const segmentsChanged = segmentDefs.some((s) => {
    const a = appliedSegments[s.key];
    const d = draftSegments[s.key];
    if (Array.isArray(a) && Array.isArray(d)) {
      return a.length !== d.length || a.some((x) => !d.includes(x));
    }
    return a !== d;
  });

  const hasUnsavedChanges = conditionsChanged || segmentsChanged;
  const pendingChangesCount = (conditionsChanged ? 1 : 0) + (segmentsChanged ? 1 : 0);

  // ── Applied segment chips (used for Reset-disabled logic) ────────────────
  const activeSegmentChips: { key: string; label: string; value: string }[] = [];
  segmentDefs.forEach((s) => {
    const v = appliedSegments[s.key];
    if (isSegmentDefault(s.key, v)) return;
    if (Array.isArray(v)) {
      v.forEach((opt) => activeSegmentChips.push({ key: s.key, label: s.label, value: opt }));
    } else {
      activeSegmentChips.push({ key: s.key, label: s.label, value: v });
    }
  });

  // ── Draft chips — what the filter panel SHOWS (the pending selection) ────
  const draftSegmentChips: { key: string; label: string; value: string }[] = [];
  segmentDefs.forEach((s) => {
    const v = draftSegments[s.key];
    if (isSegmentDefault(s.key, v)) return;
    if (Array.isArray(v)) {
      v.forEach((opt) => draftSegmentChips.push({ key: s.key, label: s.label, value: opt }));
    } else {
      draftSegmentChips.push({ key: s.key, label: s.label, value: v });
    }
  });

  const draftActiveSegmentCount = segmentDefs.filter(
    (s) => !isSegmentDefault(s.key, draftSegments[s.key])
  ).length;

  // ── Cohort calc ──────────────────────────────────────────────────────────
  // "any" mode → all-chronic aggregate cohort
  // "select" mode → weighted aggregate across appliedConditions (empty = empty state, handled below)
  const selected = useMemo<Condition>(() => {
    let base: Condition;
    if (appliedMode === "any") {
      base = allConditions;
    } else if (appliedConditions.length === 0) {
      // Should never render with this state (empty-state guard catches it),
      // but provide a safe fallback so calculations don't blow up.
      base = allConditions;
    } else if (appliedConditions.length === 1) {
      base = conditions.find((c) => c.name === appliedConditions[0]) ?? allConditions;
    } else {
      const sel = conditions.filter((c) => appliedConditions.includes(c.name));
      const total = sel.reduce((sum, c) => sum + c.patients, 0);
      if (total === 0) {
        base = allConditions;
      } else {
        const wAvg = (key: keyof Condition) =>
          +(sel.reduce((s, c) => s + (c[key] as number) * c.patients, 0) / total).toFixed(1);
        const wRound = (key: keyof Condition) =>
          Math.round(sel.reduce((s, c) => s + (c[key] as number) * c.patients, 0) / total);
        base = {
          name: `${sel.length} conditions selected`,
          snomed: "Multiple",
          icd: "Multiple",
          patients: total,
          pct: +((total / TOTAL_POPULATION) * 100).toFixed(1),
          baseMissed: wAvg("baseMissed"),
          engagement: wRound("engagement"),
          refill: wRound("refill"),
          follow: wRound("follow"),
          isAll: false,
        };
      }
    }

    // Layer segment adjustments
    let patientMul = 1;
    let engDelta = 0;
    let refDelta = 0;
    let folDelta = 0;
    let missedFac = 1;

    segmentDefs.forEach((seg) => {
      const v = appliedSegments[seg.key];
      if (isSegmentDefault(seg.key, v)) return;

      if (Array.isArray(v)) {
        let sumPat = 0, sumEng = 0, sumRef = 0, sumFol = 0, sumMiss = 0;
        v.forEach((opt) => {
          const adj = segmentMultipliers[seg.key]?.[opt];
          if (!adj) return;
          sumPat += adj.patients;
          sumEng += adj.engagement;
          sumRef += adj.refill;
          sumFol += adj.follow;
          sumMiss += adj.missed;
        });
        const n = v.length || 1;
        patientMul *= sumPat;
        engDelta += sumEng / n;
        refDelta += sumRef / n;
        folDelta += sumFol / n;
        missedFac *= sumMiss / n;
      } else {
        const adj = segmentMultipliers[seg.key]?.[v];
        if (!adj) return;
        patientMul *= adj.patients;
        engDelta += adj.engagement;
        refDelta += adj.refill;
        folDelta += adj.follow;
        missedFac *= adj.missed;
      }
    });

    const clamp = (n: number, min = 0, max = 100) => Math.max(min, Math.min(max, n));

    return {
      ...base,
      patients: Math.max(1, Math.round(base.patients * patientMul)),
      engagement: clamp(base.engagement + engDelta),
      refill: clamp(base.refill + refDelta),
      follow: clamp(base.follow + folDelta),
      baseMissed: +clamp(base.baseMissed * missedFac, 0, 60).toFixed(1),
    };
  }, [appliedMode, appliedConditions, appliedSegments]);

  // ── KPI derived values ─────────────────────────────────────────────────────
  const afterMissed = +(selected.baseMissed * 0.58).toFixed(1);
  const missedReduction = +(selected.baseMissed - afterMissed).toFixed(1);
  const gapsClosed = Math.round(selected.patients * CARE_GAP_CLOSE_RATE);
  const fullJourneyAfter = +(selected.baseMissed * 0.38).toFixed(1);
  const relReduction = Math.round(
    ((selected.baseMissed - fullJourneyAfter) / Math.max(0.1, selected.baseMissed)) * 100
  );

  // ── Multi-condition flag (drives continuity-risk insight) ──────────────────
  // Only true when explicitly selecting 2+ specific conditions (not "any").
  const isMultiCondition = appliedMode === "select" && appliedConditions.length >= 2;
  const continuityRisk = isMultiCondition ? "3.1x" : "2.4x";

  // ── Dynamic Top Insights ──────────────────────────────────────────────────
  const journeyNoEng = +(selected.baseMissed * journeys[0].missedFactor).toFixed(1);
  const journeyNotify = +(selected.baseMissed * journeys[1].missedFactor).toFixed(1);
  const journeyFull = +(selected.baseMissed * journeys[4].missedFactor).toFixed(1);
  const fullJourneyReduction = Math.round(((journeyNoEng - journeyFull) / Math.max(0.1, journeyNoEng)) * 100);
  const careGapClosureRate = Math.round(CARE_GAP_CLOSE_RATE * 100);
  const partialVsFullDelta = +(journeyNotify - journeyFull).toFixed(1);
  const refillTargetGap = Math.max(0, REFILL_TARGET - selected.refill);

  const topInsights: DynamicItem[] = useMemo(() => [
    {
      title: "Full Journey Engagement Reduces Missed Appointments",
      description: `Patients completing the full journey show ${fullJourneyReduction}% lower missed appointment rates than non-engaged patients.`,
      severity: "HIGH",
      icon: TrendingDown,
      iconBg: "bg-teal-50",
      iconColor: "text-teal-600",
    },
    {
      title: "Care-Gap Closure Bottleneck Remains Material",
      description: `Only ${careGapClosureRate}% of identified care gaps are closed across the selected chronic-condition population.`,
      severity: "HIGH",
      icon: AlertTriangle,
      iconBg: "bg-rose-50",
      iconColor: "text-rose-500",
    },
    {
      title: "Partially Engaged Patients Show Elevated Missed Appointment Risk",
      description: `Patients receiving notifications only show ${partialVsFullDelta} pts higher missed appointment rates than full-journey patients.`,
      severity: "MEDIUM",
      icon: CalendarCheck,
      iconBg: "bg-amber-50",
      iconColor: "text-amber-500",
    },
    {
      title: `Multi-Condition Patients Show ${continuityRisk} Higher Continuity Risk`,
      description: `Patients managing multiple chronic conditions are estimated to be ${continuityRisk} more likely to experience follow-up interruption and incomplete care journeys.`,
      severity: "MEDIUM",
      icon: Layers,
      iconBg: "bg-violet-50",
      iconColor: "text-violet-500",
    },
    {
      title: "Refill Adherence Remains Below the 80% Target Threshold",
      description: `Refill adherence is currently ${selected.refill}%, leaving a ${refillTargetGap} pt gap to the recommended 80% adherence benchmark.`,
      severity: "MEDIUM",
      icon: Pill,
      iconBg: "bg-blue-50",
      iconColor: "text-blue-500",
    },
  ], [fullJourneyReduction, careGapClosureRate, partialVsFullDelta, continuityRisk, selected.refill, refillTargetGap]);

  // ── Dynamic Recommended Actions ────────────────────────────────────────────
  const isHighRiskSegment =
    (appliedSegments.risk === "High") ||
    (Array.isArray(appliedSegments.age) && (appliedSegments.age as string[]).includes("65+")) ||
    isMultiCondition;

  const recommendedActions: DynamicItem[] = useMemo(() => {
    if (isHighRiskSegment) {
      return [
        { title: "Prioritise Multi-Condition Patients for Care Review", description: "Recommend proactive review of patients in this segment showing missed appointments, unresolved care gaps or engagement interruption.", severity: "HIGH", icon: Users, iconBg: "bg-rose-50", iconColor: "text-rose-500" },
        { title: "Close the Care-Gap Breakpoint First", description: "Recommend focusing Malafi product improvements on moving patients from identified care gaps to completed closure.", severity: "HIGH", icon: Target, iconBg: "bg-amber-50", iconColor: "text-amber-500" },
        { title: "Strengthen High-Risk Adherence Journeys", description: "Recommend testing targeted reminder, education and follow-up journeys for this segment's below-target refill adherence.", severity: "HIGH", icon: Pill, iconBg: "bg-blue-50", iconColor: "text-blue-500" },
        { title: "Target Notification-Only Patients Earlier", description: "Recommend next-step prompts or assisted scheduling pathways before notification-only patients disengage further.", severity: "MEDIUM", icon: Bell, iconBg: "bg-violet-50", iconColor: "text-violet-500" },
        { title: "Monitor Persistent Engagement Interruptions", description: "Recommend tracking repeated engagement interruption as an early warning signal for continuity-of-care risk.", severity: "MEDIUM", icon: Activity, iconBg: "bg-emerald-50", iconColor: "text-emerald-500" },
      ];
    }
    return [
      { title: "Scale Full-Journey Engagement Patterns", description: "Recommend expanding the workflows associated with the lowest missed appointment rates across chronic-condition journeys.", severity: "HIGH", icon: Sparkles, iconBg: "bg-teal-50", iconColor: "text-teal-600" },
      { title: "Prioritise Care-Gap Closure Recovery", description: "Recommend focusing product interventions on patients who enter the care-gap funnel but do not reach closure.", severity: "HIGH", icon: Target, iconBg: "bg-rose-50", iconColor: "text-rose-500" },
      { title: "Target Notification-Only Patients for Next-Step Engagement", description: "Recommend follow-up prompts or assisted scheduling pathways for patients who receive notifications but do not progress further.", severity: "MEDIUM", icon: Bell, iconBg: "bg-amber-50", iconColor: "text-amber-500" },
      { title: "Introduce Multi-Condition Engagement Monitoring", description: "Recommend monitoring patients with multiple chronic conditions for repeated engagement interruptions and incomplete follow-up activity.", severity: "MEDIUM", icon: Layers, iconBg: "bg-violet-50", iconColor: "text-violet-500" },
      { title: "Strengthen Refill Adherence Nudges", description: "Recommend testing reminder and education journeys for cohorts below the 80% refill adherence threshold.", severity: "MEDIUM", icon: Pill, iconBg: "bg-blue-50", iconColor: "text-blue-500" },
    ];
  }, [isHighRiskSegment]);

  // ── Filter handlers ────────────────────────────────────────────────────────

  // Pick the "Any" radio — switches mode, clears condition picks.
  const pickAnyMode = () => {
    setDraftMode("any");
    setDraftConditions([]);
  };

  // Pick the "Select" radio — switches mode, leaves any previous picks intact.
  const pickSelectMode = () => {
    setDraftMode("select");
  };

  // Ticking a condition checkbox: auto-flips to "select" mode if user was in "any" mode.
  const toggleDraftCondition = (name: string) =>
    setDraftConditions((prev) => {
      setDraftMode("select"); // auto-switch to select mode on any checkbox interaction
      return prev.includes(name) ? prev.filter((n) => n !== name) : [...prev, name];
    });

  const setSingleSegment = (key: string, value: string) =>
    setDraftSegments((prev) => ({ ...prev, [key]: value }));

  const toggleMultiSegment = (key: string, value: string) =>
    setDraftSegments((prev) => {
      const cur = Array.isArray(prev[key]) ? (prev[key] as string[]) : [];
      const next = cur.includes(value) ? cur.filter((v) => v !== value) : [...cur, value];
      return { ...prev, [key]: next };
    });

  const applyAll = () => {
    setAppliedMode(draftMode);
    setAppliedConditions(draftConditions);
    setAppliedSegments(draftSegments);
    setConditionsOpen(false);
    setSegmentsOpen(false);
  };

  const resetAll = () => {
    setDraftMode("any");
    setDraftConditions([]);
    setDraftSegments(DEFAULT_SEGMENTS);
    setAppliedMode("any");
    setAppliedConditions([]);
    setAppliedSegments(DEFAULT_SEGMENTS);
    setConditionsOpen(false);
    setSegmentsOpen(false);
  };

  const discardDraftChanges = () => {
    setDraftMode(appliedMode);
    setDraftConditions(appliedConditions);
    setDraftSegments(appliedSegments);
  };

  // Chip removal edits the DRAFT only — the page re-filters only after Apply.
  const removeConditionChip = (name: string) => {
    setDraftConditions((prev) => prev.filter((n) => n !== name));
  };

  const removeSegmentChip = (key: string, value: string) => {
    setDraftSegments((prev) => {
      const cur = prev[key];
      if (Array.isArray(cur)) {
        return { ...prev, [key]: cur.filter((v) => v !== value) };
      }
      return { ...prev, [key]: DEFAULT_SEGMENTS[key] };
    });
  };

  const fmt2 = (n: number) => n.toFixed(1);

  // ── Trigger label for the conditions dropdown ──────────────────────────────
  const conditionsTriggerLabel = (() => {
    if (draftMode === "any") return "Any Chronic Condition";
    if (draftConditions.length === 0) return "Select Chronic Condition";
    if (draftConditions.length === 1) return draftConditions[0];
    return `${draftConditions.length} conditions`;
  })();

  // Empty state condition: user is in "select" mode but hasn't picked any (after Apply).
  const isEmptyState = appliedMode === "select" && appliedConditions.length === 0;

  return (
    <div className="bg-slate-50 min-h-screen px-3 sm:px-4 md:px-6 lg:px-8 py-4 sm:py-5 md:py-6">
      {/* ═══════════════════════════════════════════════════════════════════
          UNIFIED FILTER BAR
          ═══════════════════════════════════════════════════════════════════ */}
      <div className="bg-white rounded-xl border border-slate-200 p-3 mb-5">
        <div className="flex items-center gap-1.5 mb-3 px-1">
          <SlidersHorizontal size={14} className="text-slate-400" />
          <h2 className="text-xs font-semibold uppercase tracking-wide text-slate-500">
            Chronic Conditions and Patient Segmentation
          </h2>
        </div>

        <div className="flex items-start justify-between gap-3 flex-wrap">
          <div className="flex items-start gap-2 flex-wrap flex-1 min-w-0">
            {/* ── Condition dropdown trigger ───────────────────────────── */}
            <div className="relative" ref={conditionsRef}>
              <button
                onClick={() => setConditionsOpen((v) => !v)}
                className={`flex items-center justify-between gap-2 pr-3 pl-4 py-2 rounded-lg border text-sm font-medium bg-white hover:bg-slate-50 focus:outline-none cursor-pointer min-w-[240px] transition-colors ${conditionsChanged ? "border-teal-400 text-teal-700 ring-1 ring-teal-100" : "border-slate-200 text-slate-700"}`}
              >
                <span className="flex items-center gap-2">
                  {conditionsTriggerLabel}
                  {conditionsChanged && <span className="h-1.5 w-1.5 rounded-full bg-teal-500" />}
                </span>
                <ChevronDown size={14} className={`text-slate-400 transition-transform ${conditionsOpen ? "rotate-180" : ""}`} />
              </button>

              {conditionsOpen && (
                <div className="absolute top-full left-0 mt-1.5 z-40 w-[340px] bg-white border border-slate-200 rounded-lg shadow-xl overflow-hidden">
                  <div className="flex items-center justify-between px-3 py-2 border-b border-slate-100 bg-slate-50">
                    <span className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
                      Filter by condition
                    </span>
                    <span className="group relative inline-flex">
                      <HelpCircle size={12} className="text-slate-400 hover:text-slate-600 cursor-help" />
                      <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute right-0 top-full mt-1.5 z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
                        {tooltips.filterConditions}
                      </span>
                    </span>
                  </div>

                  {/* ── Mode radios ──────────────────────────────────────── */}
                  <div className="p-2 space-y-1">
                    {/* "Any Chronic Condition" radio */}
                    <button
                      onClick={pickAnyMode}
                      className={`w-full flex items-center gap-2.5 px-2.5 py-2 text-xs font-medium rounded-md transition-colors text-left ${draftMode === "any" ? "bg-teal-50 text-teal-900" : "hover:bg-slate-50 text-slate-700"}`}
                    >
                      <span className={`h-4 w-4 rounded-full border-2 flex items-center justify-center shrink-0 ${draftMode === "any" ? "border-teal-500" : "border-slate-300"}`}>
                        {draftMode === "any" && <span className="h-2 w-2 rounded-full bg-teal-500" />}
                      </span>
                      <span className="flex-1">Any Chronic Condition</span>
                      <span className="text-[10px] text-slate-500 tabular-nums">{fmt.format(TOTAL_POPULATION)}</span>
                    </button>

                    {/* "Select Chronic Condition" radio */}
                    <button
                      onClick={pickSelectMode}
                      className={`w-full flex items-center gap-2.5 px-2.5 py-2 text-xs font-medium rounded-md transition-colors text-left ${draftMode === "select" ? "bg-teal-50 text-teal-900" : "hover:bg-slate-50 text-slate-700"}`}
                    >
                      <span className={`h-4 w-4 rounded-full border-2 flex items-center justify-center shrink-0 ${draftMode === "select" ? "border-teal-500" : "border-slate-300"}`}>
                        {draftMode === "select" && <span className="h-2 w-2 rounded-full bg-teal-500" />}
                      </span>
                      <span className="flex-1">Select Chronic Condition</span>
                      <span className="text-[10px] text-slate-400">
                        {draftMode === "select" && draftConditions.length > 0
                          ? `${draftConditions.length} picked`
                          : "pick below"}
                      </span>
                    </button>
                  </div>

                  <div className="border-t border-slate-100" />

                  {/* ── Condition checkbox list ─────────────────────────── */}
                  <div className="max-h-[280px] overflow-y-auto py-1">
                    {conditions.map((c) => {
                      // In "any" mode, checkboxes appear unchecked and inert-looking
                      // but ticking one auto-flips to "select" mode and adds it.
                      const checked = draftMode === "select" && draftConditions.includes(c.name);
                      const dimmed = draftMode === "any";
                      return (
                        <button
                          key={c.name}
                          onClick={() => toggleDraftCondition(c.name)}
                          className={`w-full flex items-center gap-2.5 px-3 py-2 text-xs transition-colors text-left ${checked ? "bg-teal-50" : "hover:bg-slate-50"}`}
                        >
                          <span
                            className={`h-4 w-4 rounded border flex items-center justify-center shrink-0 ${checked ? "bg-teal-500 border-teal-500" : `bg-white border-slate-300 ${dimmed ? "opacity-50" : ""}`}`}
                          >
                            {checked && <Check size={11} className="text-white" />}
                          </span>
                          <span className={`flex-1 ${checked ? "text-teal-900 font-medium" : dimmed ? "text-slate-500" : "text-slate-700"}`}>
                            {c.name}
                          </span>
                          <span className={`text-[10px] tabular-nums ${dimmed ? "text-slate-400" : "text-slate-500"}`}>{fmt.format(c.patients)}</span>
                        </button>
                      );
                    })}
                  </div>

                  {/* Done button */}
                  <div className="px-3 py-2.5 border-t border-slate-200 bg-slate-50">
                    <button
                      onClick={() => setConditionsOpen(false)}
                      className="w-full text-xs font-semibold text-white bg-teal-500 hover:bg-teal-600 px-4 py-2 rounded-lg transition-colors shadow-sm"
                    >
                      Done
                    </button>
                  </div>
                </div>
              )}
            </div>

            {/* ── Segmentation dropdown trigger ────────────────────────── */}
            <div className="relative" ref={segmentsRef}>
              <button
                onClick={() => setSegmentsOpen((v) => !v)}
                className={`flex items-center gap-2 pr-3 pl-3.5 py-2 rounded-lg border text-sm font-medium bg-white hover:bg-slate-50 focus:outline-none cursor-pointer transition-colors ${segmentsChanged ? "border-teal-400 text-teal-700 ring-1 ring-teal-100" : "border-slate-200 text-slate-700"}`}
              >
                <SlidersHorizontal size={14} className={segmentsChanged ? "text-teal-600" : "text-slate-500"} />
                <span>Segmentation</span>
                {draftActiveSegmentCount > 0 && (
                  <span className={`text-[10px] font-bold px-1.5 py-0.5 rounded-full tabular-nums ${segmentsChanged ? "bg-teal-500 text-white" : "bg-slate-200 text-slate-700"}`}>
                    {draftActiveSegmentCount}
                  </span>
                )}
                {segmentsChanged && draftActiveSegmentCount === 0 && <span className="h-1.5 w-1.5 rounded-full bg-teal-500" />}
                <ChevronDown size={14} className={`text-slate-400 transition-transform ${segmentsOpen ? "rotate-180" : ""}`} />
              </button>

              {segmentsOpen && (
                <div className="absolute top-full left-0 mt-1.5 z-40 w-[380px] bg-white border border-slate-200 rounded-lg shadow-xl overflow-hidden">
                  <div className="flex items-center justify-between px-3 py-2 border-b border-slate-100 bg-slate-50">
                    <span className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
                      Segment patients by
                    </span>
                    <span className="group relative inline-flex">
                      <HelpCircle size={12} className="text-slate-400 hover:text-slate-600 cursor-help" />
                      <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute right-0 top-full mt-1.5 z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
                        {tooltips.filterSegments}
                      </span>
                    </span>
                  </div>

                  <div className="max-h-[420px] overflow-y-auto p-3 space-y-3">
                    {segmentDefs.map((seg) => (
                      <div key={seg.key}>
                        <label className="text-[10px] font-semibold uppercase tracking-wide text-slate-500 mb-1.5 flex items-center gap-1.5">
                          {seg.label}
                          {seg.multi && (
                            <span className="text-[9px] font-medium text-teal-600 bg-teal-50 px-1.5 py-0.5 rounded normal-case tracking-normal">
                              multi-select
                            </span>
                          )}
                        </label>
                        <div className="flex flex-wrap gap-1">
                          {seg.multi ? (
                            seg.options.map((opt) => {
                              const arr = Array.isArray(draftSegments[seg.key]) ? (draftSegments[seg.key] as string[]) : [];
                              const isActive = arr.includes(opt);
                              return (
                                <button
                                  key={opt}
                                  onClick={() => toggleMultiSegment(seg.key, opt)}
                                  className={`text-[11px] px-2.5 py-1 rounded-md border transition-colors font-medium flex items-center gap-1 ${isActive ? "bg-teal-500 text-white border-teal-500" : "bg-white border-slate-200 text-slate-700 hover:bg-slate-50"}`}
                                >
                                  {isActive && <Check size={10} />}
                                  {opt}
                                </button>
                              );
                            })
                          ) : (
                            seg.options.map((opt) => {
                              const isActive = draftSegments[seg.key] === opt;
                              return (
                                <button
                                  key={opt}
                                  onClick={() => setSingleSegment(seg.key, opt)}
                                  className={`text-[11px] px-2.5 py-1 rounded-md border transition-colors font-medium ${isActive ? "bg-teal-500 text-white border-teal-500" : "bg-white border-slate-200 text-slate-700 hover:bg-slate-50"}`}
                                >
                                  {opt}
                                </button>
                              );
                            })
                          )}
                        </div>
                      </div>
                    ))}
                  </div>

                  <div className="px-3 py-2.5 border-t border-slate-200 bg-slate-50">
                    <button
                      onClick={() => setSegmentsOpen(false)}
                      className="w-full text-xs font-semibold text-white bg-teal-500 hover:bg-teal-600 px-4 py-2 rounded-lg transition-colors shadow-sm"
                    >
                      Done
                    </button>
                  </div>
                </div>
              )}
            </div>

            {/* ── Selected condition chips (only in "select" mode) ────── */}
            {draftMode === "select" && draftConditions.length > 0 && (
              <div className="flex items-center gap-1.5 flex-wrap">
                {draftConditions.map((name) => {
                  const pending =
                    appliedMode !== "select" || !appliedConditions.includes(name);
                  return (
                    <span
                      key={name}
                      className={`inline-flex items-center gap-1.5 pl-2.5 pr-1 py-1 rounded-full border text-xs font-medium transition-colors ${
                        pending
                          ? "bg-white border-dashed border-teal-300 text-teal-600"
                          : "bg-teal-50 border-teal-200 text-teal-700"
                      }`}
                    >
                      {name}
                      <button onClick={() => removeConditionChip(name)} className="h-4 w-4 rounded-full hover:bg-teal-200 flex items-center justify-center transition-colors" aria-label={`Remove ${name}`}>
                        <X size={11} />
                      </button>
                    </span>
                  );
                })}
              </div>
            )}

            {/* ── Selected segment chips ──────────────────────────────── */}
            {draftSegmentChips.length > 0 && (
              <div className="flex items-center gap-1.5 flex-wrap">
                {draftSegmentChips.map((chip) => {
                  const appliedVal = appliedSegments[chip.key];
                  const pending = Array.isArray(appliedVal)
                    ? !appliedVal.includes(chip.value)
                    : appliedVal !== chip.value;
                  return (
                    <span
                      key={`${chip.key}-${chip.value}`}
                      className={`inline-flex items-center gap-1.5 pl-2 pr-1 py-1 rounded-md border text-[11px] font-medium transition-colors ${
                        pending ? "bg-white border-dashed border-slate-300" : "bg-slate-100 border-slate-200 text-slate-700"
                      }`}
                    >
                      <span className="text-slate-500">{chip.label}:</span>
                      <span className="font-semibold text-slate-800">{chip.value}</span>
                      <button onClick={() => removeSegmentChip(chip.key, chip.value)} className="h-4 w-4 rounded-full hover:bg-slate-300 flex items-center justify-center transition-colors" aria-label={`Remove ${chip.label} ${chip.value}`}>
                        <X size={10} />
                      </button>
                    </span>
                  );
                })}
              </div>
            )}
          </div>

          {/* Right: global actions */}
          <div className="flex items-center gap-2 shrink-0">
            {hasUnsavedChanges && (
              <button onClick={discardDraftChanges} className="text-[11px] font-medium text-slate-500 hover:text-slate-700 px-2 py-1.5">
                Discard changes
              </button>
            )}
            <button
              onClick={resetAll}
              disabled={appliedMode === "any" && activeSegmentChips.length === 0 && !hasUnsavedChanges}
              className="flex items-center gap-1.5 px-3 py-2 rounded-lg border border-slate-200 text-xs font-medium text-slate-600 bg-white hover:bg-slate-50 disabled:text-slate-300 disabled:cursor-not-allowed disabled:hover:bg-white transition-colors"
            >
              <RotateCcw size={12} />
              Reset
            </button>
            <button
              onClick={applyAll}
              disabled={!hasUnsavedChanges}
              className={`flex items-center gap-1.5 px-4 py-2 rounded-lg text-xs font-semibold text-white transition-all ${hasUnsavedChanges ? "bg-teal-500 hover:bg-teal-600 ring-2 ring-teal-200 shadow-sm" : "bg-slate-300 cursor-not-allowed"}`}
            >
              Apply
              {hasUnsavedChanges && pendingChangesCount > 0 && (
                <span className="bg-white/25 text-[10px] font-bold px-1.5 py-0.5 rounded-full">{pendingChangesCount}</span>
              )}
            </button>
          </div>
        </div>
      </div>

      {/* ═══════════════════════════════════════════════════════════════════
          EMPTY STATE — "select" mode with no conditions applied
          ═══════════════════════════════════════════════════════════════════ */}
      {isEmptyState ? (
        <EmptyConditionsState
          onPickAny={() => {
            setDraftMode("any");
            setDraftConditions([]);
            setAppliedMode("any");
            setAppliedConditions([]);
          }}
          onOpenPicker={() => setConditionsOpen(true)}
        />
      ) : (
        <>
          {/* ═══════════════════════════════════════════════════════════════════
              KPI CARDS
              ═══════════════════════════════════════════════════════════════════ */}
          <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-3 mb-5">
            <KpiCard label="Patients" value={fmt.format(selected.patients)} delta="Selected cohort" tooltip={tooltips.kpiPatients} />
            <KpiCard label="Engagement Score" value={`${fmt2(selected.engagement)}%`} delta="+18 pts vs low-engagement" deltaDir="up" tooltip={tooltips.kpiEngagement} />
            <KpiCard label="Missed Appt Rate" value={`${fmt2(afterMissed)}%`} delta={`-${fmt2(missedReduction)} pts after journey adoption`} deltaDir="up" deltaInverted tooltip={tooltips.kpiMissed} />
            <KpiCard label="Care Gaps Closed" value={fmt.format(gapsClosed)} delta="+31% closed via reminders" deltaDir="up" tooltip={tooltips.kpiCareGaps} />
            <KpiCard label="Refill Adherence" value={`${fmt2(selected.refill)}%`} delta={`${fmt2(refillTargetGap)} pt gap to 80% target`} deltaDir="up" tooltip={tooltips.kpiRefill} />
            <KpiCard label="Follow-up Completion" value={`${fmt2(selected.follow)}%`} delta="+16 pts with follow-up messaging" deltaDir="up" tooltip={tooltips.kpiFollow} />
          </div>

          {/* ═══════════════════════════════════════════════════════════════════
              3-COLUMN ANALYTICS GRID
              ═══════════════════════════════════════════════════════════════════ */}
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4 mb-4">
            <div className="bg-white rounded-xl border border-slate-200 p-4 h-full flex flex-col">
              <CardTitleWithInfo
                title="Journey Impact on Missed Appointments"
                subtitle="Missed appt rates by digital journey engagement level."
                tooltip={tooltips.journeyImpact}
              />
              <JourneyImpactBars selected={selected} />
            </div>

            <div className="bg-white rounded-xl border border-slate-200 p-4 h-full flex flex-col">
              <CardTitleWithInfo
                title="Care Gap Closure Funnel"
                subtitle="How the application moves patients from outreach to completed care."
                tooltip={tooltips.careGapFunnel}
              />
              <CareGapFunnel selected={selected} />
            </div>

            <div className="bg-white rounded-xl border border-slate-200 p-4 h-full flex flex-col">
              <CardTitleWithInfo
                title="Top Insights"
                subtitle="AI-detected findings for the selected cohort."
                tooltip={tooltips.topInsights}
                icon={<Sparkles size={16} className="text-teal-600" />}
                iconBg="bg-teal-50"
              />
              <div className="space-y-2.5">
                {topInsights.map((it) => (
                  <DynamicCard key={it.title} item={it} />
                ))}
              </div>
            </div>

            <div className="bg-white rounded-xl border border-slate-200 p-4 h-full flex flex-col">
              <CardTitleWithInfo
                title="Feature Impact by Outcome"
                subtitle="Feature-level contribution to better chronic-care behaviour."
                tooltip={tooltips.featureRadar}
              />
              <FeatureImpactRadar />
            </div>

            <div className="bg-white rounded-xl border border-slate-200 p-4 h-full flex flex-col">
              <CardTitleWithInfo
                title="Journey Drill-Through"
                subtitle="Select a journey to see the patient outcome signal for the selected cohort."
                tooltip={tooltips.journeyDrill}
              />
              <div className="flex flex-wrap gap-1.5 mb-3">
                {journeys.map((j) => (
                  <button
                    key={j.key}
                    onClick={() => {
                      setSelectedJourney(j.key);
                      if (j.key === "full") navigate("/journeys");
                    }}
                    className={`text-[10px] px-2 py-1.5 rounded-md border transition-colors font-medium ${selectedJourney === j.key ? "bg-teal-500 text-white border-teal-500" : "bg-white border-slate-200 text-slate-700 hover:bg-slate-50"}`}
                  >
                    {j.name}
                  </button>
                ))}
              </div>
              <JourneyTable
                selected={selected}
                selectedJourney={selectedJourney}
                onFullJourney={() => navigate("/journeys")}
              />
            </div>

            <div className="bg-white rounded-xl border border-slate-200 p-4 h-full flex flex-col">
              <CardTitleWithInfo
                title="Recommended Actions"
                subtitle="Operational interventions generated from journey behaviour."
                tooltip={tooltips.recommendedActions}
                icon={<Target size={16} className="text-emerald-600" />}
                iconBg="bg-emerald-50"
              />
              <div className="space-y-2.5">
                {recommendedActions.map((it) => (
                  <DynamicCard key={it.title} item={it} />
                ))}
              </div>
            </div>
          </div>

          {/* ═══════════════════════════════════════════════════════════════════
              INSIGHT FOOTER
              ═══════════════════════════════════════════════════════════════════ */}
          <div className="bg-gradient-to-r from-teal-50 to-blue-50 border border-teal-200 rounded-xl p-4 flex items-start gap-3">
            <div className="h-9 w-9 rounded-lg bg-white flex items-center justify-center shrink-0">
              <Target size={18} className="text-teal-600" />
            </div>
            <div className="flex-1">
              <div className="text-xs font-semibold text-slate-900 mb-1">Outcome Insight</div>
              <p className="text-xs text-slate-700 leading-relaxed">
                {appliedMode === "any"
                  ? "Across all chronic conditions"
                  : appliedConditions.length === 1
                    ? `${appliedConditions[0]} patients`
                    : `Across the ${appliedConditions.length} selected conditions, patients`}{" "}
                who complete the full journey show the strongest outcome signal:
                missed appointments fall from{" "}
                <span className="font-semibold">{fmt2(selected.baseMissed)}%</span> in the no-engagement cohort to{" "}
                <span className="font-semibold">{fmt2(fullJourneyAfter)}%</span>, an estimated{" "}
                <span className="font-semibold text-teal-700">{relReduction}% relative reduction</span>. The highest-value
                operating pattern is{" "}
                <span className="font-medium">
                  notification trigger → scheduling action → secure follow-up message → refill or visit completion
                </span>
                .
              </p>
            </div>
          </div>
        </>
      )}
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Sub-components
// ─────────────────────────────────────────────────────────────────────────────

// ─── Empty state — shown when in "Select" mode with no picks ─────────────────

const EmptyConditionsState: React.FC<{
  onPickAny: () => void;
  onOpenPicker: () => void;
}> = ({ onPickAny, onOpenPicker }) => (
  <div className="bg-white rounded-xl border border-slate-200 p-12 flex flex-col items-center justify-center text-center min-h-[400px]">
    <div className="h-16 w-16 rounded-full bg-teal-50 flex items-center justify-center mb-4">
      <SlidersHorizontal size={28} className="text-teal-500" />
    </div>
    <h2 className="text-lg font-semibold text-slate-900 mb-2">
      Select a chronic condition to begin
    </h2>
    <p className="text-sm text-slate-500 max-w-md mb-6 leading-relaxed">
      You've switched to <span className="font-semibold text-slate-700">Select Chronic Condition</span> mode but haven't picked any conditions yet. Choose one or more conditions, or switch back to <span className="font-semibold text-slate-700">Any Chronic Condition</span> to view all patients.
    </p>
    <div className="flex items-center gap-2">
      <button
        onClick={onOpenPicker}
        className="px-4 py-2 rounded-lg border border-slate-200 text-sm font-medium text-slate-700 bg-white hover:bg-slate-50 transition-colors"
      >
        Open condition picker
      </button>
      <button
        onClick={onPickAny}
        className="px-4 py-2 rounded-lg text-sm font-semibold text-white bg-teal-500 hover:bg-teal-600 transition-colors shadow-sm"
      >
        Switch to Any Chronic Condition
      </button>
    </div>
  </div>
);

const SeverityBadge: React.FC<{ severity: Severity }> = ({ severity }) => {
  const s = severityStyles[severity];
  return (
    <span className={`inline-flex items-center px-1.5 py-0.5 rounded text-[9px] font-bold uppercase tracking-wide ${s.bg} ${s.text}`}>
      {severity}
    </span>
  );
};

const DynamicCard: React.FC<{ item: DynamicItem }> = ({ item }) => {
  const Icon = item.icon;
  return (
    <div className="border border-slate-200 rounded-lg p-3 hover:border-slate-300 hover:bg-slate-50/50 transition-colors flex items-start gap-3">
      <div className={`h-8 w-8 rounded-lg ${item.iconBg} flex items-center justify-center shrink-0`}>
        <Icon size={14} className={item.iconColor} />
      </div>
      <div className="flex-1 min-w-0">
        <div className="flex items-center gap-2 flex-wrap">
          <span className="text-xs font-semibold text-slate-900">{item.title}</span>
          <SeverityBadge severity={item.severity} />
        </div>
        <p className="text-[11px] text-slate-600 mt-1 leading-relaxed">{item.description}</p>
      </div>
    </div>
  );
};

const KpiCard: React.FC<{
  label: string;
  value: string;
  delta: string;
  deltaDir?: "up" | "down";
  deltaInverted?: boolean;
  tooltip: string;
}> = ({ label, value, delta, deltaDir, deltaInverted, tooltip }) => {
  const isPositive = deltaInverted ? deltaDir === "up" : deltaDir === "up";
  const deltaColor = !deltaDir ? "text-slate-500" : isPositive ? "text-emerald-600" : "text-rose-600";
  return (
    <div className="bg-white rounded-xl border border-slate-200 p-4 group relative hover:border-slate-300 transition-colors cursor-help">
      <div className="text-[10px] font-semibold uppercase tracking-wide text-slate-500 flex items-center gap-1">
        {label}
        <HelpCircle size={10} className="text-slate-300" />
      </div>
      <div className="text-2xl font-bold text-slate-900 mt-2 tabular-nums">{value}</div>
      <div className={`text-[11px] font-medium mt-1 leading-tight ${deltaColor}`}>{delta}</div>

      <div className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 -bottom-2 translate-y-full z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-xl pointer-events-none">
        {tooltip}
        <span className="absolute -top-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
      </div>
    </div>
  );
};

// ─── Journey Impact Bar Chart ───────────────────────────────────────────────

const JourneyImpactBars: React.FC<{ selected: Condition }> = ({ selected }) => {
  const data = journeys.map((j) => ({
    name: j.name,
    value: +(selected.baseMissed * j.missedFactor).toFixed(1),
    color: j.key === "full" ? "#10b981" : "#10b981",
  }));
  const W = 600;
  const H = 300;
  const pad = { l: 38, r: 14, t: 18, b: 52 };
  const innerW = W - pad.l - pad.r;
  const innerH = H - pad.t - pad.b;
  const maxV = Math.max(...data.map((d) => d.value), 1) * 1.2;
  const barW = (innerW / data.length) * 0.62;
  const yTicks = [0, 5, 10, 15, 20, 25, 30];

  return (
    <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-auto">
      {yTicks.filter((v) => v <= maxV + 5).map((v) => {
        const y = pad.t + innerH - (v / maxV) * innerH;
        return (
          <g key={v}>
            <line x1={pad.l} x2={W - pad.r} y1={y} y2={y} stroke="#f1f5f9" />
            <text x={pad.l - 8} y={y + 4} textAnchor="end" fontSize="13" fill="#94a3b8">{v}%</text>
          </g>
        );
      })}
      {data.map((d, i) => {
        const x = pad.l + (i / data.length) * innerW + (innerW / data.length - barW) / 2;
        const barH = (d.value / maxV) * innerH;
        const y = pad.t + innerH - barH;
        return (
          <g key={d.name}>
            <rect x={x} y={y} width={barW} height={barH} fill={d.color} rx="6" />
            <text x={x + barW / 2} y={y - 7} textAnchor="middle" fontSize="15" fontWeight="700" fill="#0f172a">{d.value}%</text>
            {d.name.split(" + ").map((part, li) => (
              <text key={li} x={x + barW / 2} y={H - 26 + li * 14} textAnchor="middle" fontSize="12" fill="#64748b">
                {part}{li === 0 && d.name.includes(" + ") ? " +" : ""}
              </text>
            ))}
          </g>
        );
      })}
    </svg>
  );
};

// ─── Care Gap Closure Funnel ────────────────────────────────────────────────

const CareGapFunnel: React.FC<{ selected: Condition }> = ({ selected }) => {
  const base = selected.patients;
  const steps = [
    { label: "Care Gap Identified", value: base, color: "bg-blue-100", border: "border-blue-200", text: "text-blue-700", tip: "All patients in the selected cohort flagged with at least one open care gap — an overdue lab, screening, monitoring check, or follow-up visit. This is the top of the funnel and the denominator for the overall closure rate." },
    { label: "Notification Delivered", value: Math.round(base * 0.84), color: "bg-cyan-100", border: "border-cyan-200", text: "text-cyan-700", tip: "Patients who received a digital outreach (push, SMS, in-app, or email) about their open care gap. The drop from the previous step reflects unreachable or opted-out patients." },
    { label: "Patient Opened / Clicked", value: Math.round(base * 0.62), color: "bg-teal-100", border: "border-teal-200", text: "text-teal-700", tip: "Patients who actually opened or tapped the outreach. This measures whether the message landed and got attention — the first true engagement signal in the funnel." },
    { label: "Scheduled or Responded", value: Math.round(base * 0.46), color: "bg-emerald-100", border: "border-emerald-200", text: "text-emerald-700", tip: "Patients who took a next step after opening — booked an appointment, requested a refill, replied to a message, or started a relevant journey. The intent-to-action conversion point." },
    { label: "Care Gap Closed", value: Math.round(base * CARE_GAP_CLOSE_RATE), color: "bg-green-100", border: "border-green-200", text: "text-green-700", tip: "Patients whose care gap was fully resolved — the lab was completed, the visit happened, or the screening was done. Closure rate = Care Gap Closed ÷ Care Gap Identified. This is the metric behind the Care-Gap Closure insight." },
  ];

  return (
    <div className="space-y-1">
      {steps.map((s, i) => {
        const prev = i > 0 ? steps[i - 1].value : s.value;
        const conversion = i > 0 ? Math.round((s.value / Math.max(1, prev)) * 100) : 100;
        const overallPct = Math.round((s.value / Math.max(1, base)) * 100);
        const dropOff = i > 0 ? prev - s.value : 0;
        return (
          <React.Fragment key={s.label}>
            <div className={`group relative flex items-center justify-between gap-3 px-3.5 py-2 rounded-lg ${s.color} border ${s.border} cursor-help`}>
              <div className="flex items-center gap-2.5">
                <span className={`h-6 w-6 rounded-full bg-white flex items-center justify-center text-[11px] font-bold ${s.text}`}>
                  {i + 1}
                </span>
                <span className="text-sm font-semibold text-slate-800">{s.label}</span>
              </div>
              <div className="flex items-center gap-3">
                {i > 0 && <span className="text-[11px] text-slate-500 tabular-nums">{conversion}%</span>}
                <span className={`text-base font-bold tabular-nums ${s.text}`}>{fmt.format(s.value)}</span>
              </div>

              <div className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 -top-2 -translate-y-full z-50 w-72 px-3 py-2.5 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-xl pointer-events-none">
                <div className="font-semibold mb-1 flex items-center gap-2">
                  <span className="h-4 w-4 rounded-full bg-white/20 flex items-center justify-center text-[9px] font-bold">{i + 1}</span>
                  {s.label}
                </div>
                <p className="text-slate-300 mb-2">{s.tip}</p>
                <div className="space-y-0.5 pt-2 border-t border-white/10">
                  <div className="flex items-center justify-between gap-3"><span className="text-slate-400">Patients</span><span className="font-semibold tabular-nums">{fmt.format(s.value)}</span></div>
                  <div className="flex items-center justify-between gap-3"><span className="text-slate-400">% of identified gaps</span><span className="font-semibold tabular-nums">{overallPct}%</span></div>
                  {i > 0 && (
                    <>
                      <div className="flex items-center justify-between gap-3"><span className="text-emerald-300">Step conversion</span><span className="font-semibold tabular-nums">{conversion}%</span></div>
                      <div className="flex items-center justify-between gap-3"><span className="text-rose-300">Lost at this step</span><span className="font-semibold tabular-nums">{fmt.format(dropOff)}</span></div>
                    </>
                  )}
                </div>
                <span className="absolute -bottom-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
              </div>
            </div>
            {i < steps.length - 1 && (
              <div className="flex justify-center">
                <ArrowRight size={14} className="text-slate-300 rotate-90" />
              </div>
            )}
          </React.Fragment>
        );
      })}
    </div>
  );
};

// ─── Feature Impact Radar Chart ─────────────────────────────────────────────

const FeatureImpactRadar: React.FC = () => {
  const W = 360;
  const H = 300;
  const cx = W / 2;
  const cy = 142;
  const radius = 108;
  const axes = ["Engagement", "Missed Appt", "Refill", "Follow-up"];
  const angleStep = (Math.PI * 2) / axes.length;

  const axisPoint = (i: number, r: number) => ({
    x: cx + r * Math.cos(angleStep * i - Math.PI / 2),
    y: cy + r * Math.sin(angleStep * i - Math.PI / 2),
  });

  const rings = [25, 50, 75, 100];
  const features = Object.entries(featureImpact);

  return (
    <div>
      <svg viewBox={`0 0 ${W} ${H}`} className="w-full h-auto">
        {rings.map((r) => {
          const points = axes.map((_, i) => {
            const p = axisPoint(i, (r / 100) * radius);
            return `${p.x},${p.y}`;
          }).join(" ");
          return <polygon key={r} points={points} fill="none" stroke="#e2e8f0" strokeDasharray={r === 100 ? "" : "3 3"} />;
        })}

        {axes.map((_, i) => {
          const p = axisPoint(i, radius);
          return <line key={i} x1={cx} y1={cy} x2={p.x} y2={p.y} stroke="#cbd5e1" strokeWidth="1" />;
        })}

        {axes.map((label, i) => {
          const p = axisPoint(i, radius + 20);
          return (
            <text key={label} x={p.x} y={p.y} textAnchor="middle" dominantBaseline="middle" fontSize="13" fontWeight="700" fill="#334155">{label}</text>
          );
        })}

        {features.map(([name, values]) => {
          const color = featureColors[name];
          const points = values.map((v, i) => {
            const p = axisPoint(i, (v / 100) * radius);
            return `${p.x},${p.y}`;
          }).join(" ");
          return <polygon key={name} points={points} fill={color} fillOpacity="0.08" stroke={color} strokeWidth="2" />;
        })}
      </svg>

      <div className="grid grid-cols-2 gap-x-3 gap-y-1.5 mt-3 px-2">
        {features.map(([name]) => (
          <div key={name} className="flex items-center gap-1.5 text-[11px]">
            <span className="h-2.5 w-2.5 rounded-sm shrink-0" style={{ backgroundColor: featureColors[name] }} />
            <span className="text-slate-600 truncate">{name}</span>
          </div>
        ))}
      </div>
    </div>
  );
};

// ─── Journey Drill-Through Table ────────────────────────────────────────────

const JourneyTable: React.FC<{
  selected: Condition;
  selectedJourney: string;
  onFullJourney?: () => void;
}> = ({ selected, selectedJourney, onFullJourney }) => (
  <div className="overflow-x-auto">
    <table className="w-full text-xs">
      <thead>
        <tr className="text-left text-[10px] text-slate-500 font-semibold uppercase tracking-wide border-b border-slate-100">
          <th className="py-2 pr-2">Journey</th>
          <th className="py-2 px-2 text-right">Engaged</th>
          <th className="py-2 px-2 text-right">Missed Appt</th>
          <th className="py-2 px-2 text-right">Gap Closure</th>
          <th className="py-2 px-2 text-right">Refill</th>
          <th className="py-2 pl-2">Signal</th>
        </tr>
      </thead>
      <tbody className="divide-y divide-slate-100">
        {journeys.map((j) => {
          const engaged = Math.round(selected.patients * j.share);
          const missed = +(selected.baseMissed * j.missedFactor).toFixed(0);
          const refill = Math.round(Math.min(96, Math.max(0, selected.refill + j.refillBoost)));
          const isActive = j.key === selectedJourney;
          const isFull = j.key === "full";
          return (
            <tr
              key={j.key}
              onClick={() => isFull && onFullJourney?.()}
              className={`text-slate-700 ${isActive ? "bg-teal-50/50" : "hover:bg-slate-50/60"} ${isFull ? "cursor-pointer" : ""}`}
            >
              <td className="py-2.5 pr-2 font-semibold text-slate-900">
                {j.name}
                {isFull && <span className="ml-1.5 text-[9px] font-medium text-teal-600">View →</span>}
              </td>
              <td className="py-2.5 px-2 text-right tabular-nums">{fmt.format(engaged)}</td>
              <td className="py-2.5 px-2 text-right tabular-nums">{missed}%</td>
              <td className="py-2.5 px-2 text-right tabular-nums">{j.gap}%</td>
              <td className="py-2.5 px-2 text-right tabular-nums">{refill}%</td>
              <td className="py-2.5 pl-2">
                <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-semibold whitespace-nowrap ${signalColors[j.signal]}`}>
                  {j.signal}
                </span>
              </td>
            </tr>
          );
        })}
      </tbody>
    </table>
  </div>
);

export default ChronicConditionsPage;