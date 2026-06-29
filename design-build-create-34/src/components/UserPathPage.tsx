import React, { useEffect, useMemo, useRef, useState } from "react";

import {
  GitBranch,
  ArrowRight,
  Users,
  Clock,
  TrendingUp,
  Filter,
  Loader2,
  AlertCircle,
  Lock,
  FlaskConical,
  Pill,
  ClipboardList,
  CalendarCheck,
  FileEdit,
  Video,
  CheckSquare,
  MessageCircle,
  Bell,
  LogOut,
  FileText,
  Stethoscope,
  CreditCard,
  Send,
  UserCheck,
  Download,
  Sparkles,
  Award,
  AlertTriangle,
  Target,
  X,
  Check,
  ChevronDown,
  HelpCircle,
  RotateCcw,
  SlidersHorizontal,
  ShieldCheck,
  type LucideIcon,

} from "lucide-react";
import { useUserJourneys } from "@/hooks/useUserJourneys";

// ─────────────────────────────────────────────────────────────────────────────
// SHARED FILTER BAR — Chronic Conditions and Patient Segmentation
//
// Used by both the Chronic Conditions page and the Patient Journey page.
// Fully self-contained: owns its own draft state and emits applied state
// via onApply / onReset. Parent pages don't need to know about draft state.
// ─────────────────────────────────────────────────────────────────────────────

export type ConditionMode = "all" | "none" | "any" | "select";

// Built-in radio labels. Override via `modeLabels` prop if needed.
const DEFAULT_MODE_LABELS: Record<ConditionMode, string> = {
  all: "All Patients",
  none: "No Chronic Conditions",
  any: "Any Chronic Condition",
  select: "Select Chronic Condition",
};

export interface FilterState {
  mode: ConditionMode;
  conditions: string[];
  segments: Record<string, string | string[]>;
}

export interface ConditionDef {
  name: string;
  patients: number;
}

export interface SegmentDef {
  key: string;
  label: string;
  options: string[];
  multi?: boolean;
}

interface Props {
  conditions: ConditionDef[];
  segmentDefs: SegmentDef[];
  defaultSegments: Record<string, string | string[]>;
  totalPopulation: number;
  /** Called when the user clicks Apply. Receives the committed filter state. */
  onApply: (state: FilterState) => void;
  /** Called when the user clicks Reset. */
  onReset?: () => void;
  /** Optional initial state (otherwise starts with defaultMode + default segments). */
  initialState?: FilterState;
  /** Which mode radios to render. Default: ["any", "select"] (Chronic Conditions style). */
  modes?: ConditionMode[];
  /** Initial mode. Default: first mode in `modes`. */
  defaultMode?: ConditionMode;
  /** Optional count shown next to each radio (e.g. 10,340 for "Any Chronic Condition"). */
  modeCounts?: Partial<Record<ConditionMode, number>>;
  /** Optional label overrides per mode. */
  modeLabels?: Partial<Record<ConditionMode, string>>;
}

const isSegmentDefault = (
  key: string,
  value: string | string[],
  defaults: Record<string, string | string[]>,
) => {
  const def = defaults[key];
  if (Array.isArray(def) && Array.isArray(value)) return value.length === 0;
  return value === def;
};

const fmt = new Intl.NumberFormat("en-US");

const TOOLTIP_CONDITIONS =
  "Choose 'All Patients' for everyone, 'No Chronic Conditions' for non-chronic only, 'Any Chronic Condition' for all chronic patients, or 'Select Chronic Condition' to pick specific conditions. Ticking a checkbox auto-switches to 'Select' mode.";
const TOOLTIP_SEGMENTS =
  "Narrow the cohort by patient attributes (age, sex, region, time period). Age Band is multi-select; all other segments are single-select. Changes apply only when you click Apply.";

const ChronicSegmentFilterBar: React.FC<Props> = ({
  conditions,
  segmentDefs,
  defaultSegments,
  totalPopulation,
  onApply,
  onReset,
  initialState,
  modes,
  defaultMode,
  modeCounts,
  modeLabels,
}) => {
  // Resolve the effective set of modes and the default mode.
  const effectiveModes: ConditionMode[] = useMemo(
    () => (modes && modes.length > 0 ? modes : ["any", "select"]),
    [modes],
  );
  const effectiveDefaultMode: ConditionMode = useMemo(() => {
    if (defaultMode && effectiveModes.includes(defaultMode)) return defaultMode;
    return effectiveModes[0];
  }, [defaultMode, effectiveModes]);

  const labelFor = (m: ConditionMode) => modeLabels?.[m] ?? DEFAULT_MODE_LABELS[m];
  const countFor = (m: ConditionMode): number | null => {
    if (modeCounts && typeof modeCounts[m] === "number") return modeCounts[m] as number;
    // Sensible fallback: "any" → totalPopulation
    if (m === "any") return totalPopulation;
    return null;
  };

  const ALL_CONDITION_NAMES = conditions.map((c) => c.name);

  // Applied = the last-committed state. Draft = pending edits in the panel.
  const [appliedMode, setAppliedMode] = useState<ConditionMode>(
    initialState?.mode ?? effectiveDefaultMode,
  );
  const [appliedConditions, setAppliedConditions] = useState<string[]>(
    initialState?.conditions ?? [],
  );
  const [appliedSegments, setAppliedSegments] = useState<
    Record<string, string | string[]>
  >(initialState?.segments ?? defaultSegments);

  const [draftMode, setDraftMode] = useState<ConditionMode>(appliedMode);
  const [draftConditions, setDraftConditions] = useState<string[]>(appliedConditions);
  const [draftSegments, setDraftSegments] = useState<Record<string, string | string[]>>(
    appliedSegments,
  );

  const [conditionsOpen, setConditionsOpen] = useState(false);
  const [segmentsOpen, setSegmentsOpen] = useState(false);

  const conditionsRef = useRef<HTMLDivElement>(null);
  const segmentsRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const onClickOutside = (e: MouseEvent) => {
      if (conditionsRef.current && !conditionsRef.current.contains(e.target as Node))
        setConditionsOpen(false);
      if (segmentsRef.current && !segmentsRef.current.contains(e.target as Node))
        setSegmentsOpen(false);
    };
    document.addEventListener("mousedown", onClickOutside);
    return () => document.removeEventListener("mousedown", onClickOutside);
  }, []);

  // ── Diff detection ──────────────────────────────────────────────────────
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

  // ── Chip lists ──────────────────────────────────────────────────────────
  const activeSegmentChips: { key: string; label: string; value: string }[] = [];
  segmentDefs.forEach((s) => {
    const v = appliedSegments[s.key];
    // if (isSegmentDefault(s.key, v, defaultSegments)) return;
    if (Array.isArray(v)) {
      v.forEach((opt) =>
        activeSegmentChips.push({ key: s.key, label: s.label, value: opt }),
      );
    } else {
      activeSegmentChips.push({ key: s.key, label: s.label, value: v });
    }
  });

  const draftSegmentChips: { key: string; label: string; value: string }[] = [];
  segmentDefs.forEach((s) => {
    const v = draftSegments[s.key];
    // if (isSegmentDefault(s.key, v, defaultSegments)) return;
    if (Array.isArray(v)) {
      v.forEach((opt) =>
        draftSegmentChips.push({ key: s.key, label: s.label, value: opt }),
      );
    } else {
      draftSegmentChips.push({ key: s.key, label: s.label, value: v });
    }
  });

  const draftActiveSegmentCount = segmentDefs.filter(
    (s) => !isSegmentDefault(s.key, draftSegments[s.key], defaultSegments),
  ).length;

  // ── Handlers ────────────────────────────────────────────────────────────
  // Picking any non-select mode ("all", "none", "any") clears condition picks.
  // Picking "select" leaves prior picks intact.
  const pickMode = (m: ConditionMode) => {
    setDraftMode(m);
    if (m !== "select") setDraftConditions([]);
  };
  const toggleDraftCondition = (name: string) =>
    setDraftConditions((prev) => {
      setDraftMode("select"); // auto-switch to select mode
      return prev.includes(name) ? prev.filter((n) => n !== name) : [...prev, name];
    });
  const setSingleSegment = (key: string, value: string) =>
    setDraftSegments((prev) => ({ ...prev, [key]: value }));
  const toggleMultiSegment = (key: string, value: string) =>
    setDraftSegments((prev) => {
      const cur = Array.isArray(prev[key]) ? (prev[key] as string[]) : [];
      const next = cur.includes(value)
        ? cur.filter((v) => v !== value)
        : [...cur, value];
      return { ...prev, [key]: next };
    });

  const applyAll = () => {
    setAppliedMode(draftMode);
    setAppliedConditions(draftConditions);
    setAppliedSegments(draftSegments);
    setConditionsOpen(false);
    setSegmentsOpen(false);
    onApply({ mode: draftMode, conditions: draftConditions, segments: draftSegments });
  };

  const resetAll = () => {
    setDraftMode(effectiveDefaultMode);
    setDraftConditions([]);
    setDraftSegments(defaultSegments);
    setAppliedMode(effectiveDefaultMode);
    setAppliedConditions([]);
    setAppliedSegments(defaultSegments);
    setConditionsOpen(false);
    setSegmentsOpen(false);
    onApply({ mode: effectiveDefaultMode, conditions: [], segments: defaultSegments });
    onReset?.();
  };

  const discardDraftChanges = () => {
    setDraftMode(appliedMode);
    setDraftConditions(appliedConditions);
    setDraftSegments(appliedSegments);
  };

  const removeConditionChip = (name: string) => {
    setDraftConditions((prev) => prev.filter((n) => n !== name));
  };
  const removeSegmentChip = (key: string, value: string) => {
    setDraftSegments((prev) => {
      const cur = prev[key];
      if (Array.isArray(cur)) {
        return { ...prev, [key]: cur.filter((v) => v !== value) };
      }
      return { ...prev, [key]: defaultSegments[key] };
    });
  };

  // Trigger label
  const conditionsTriggerLabel = useMemo(() => {
    if (draftMode === "select") {
      if (draftConditions.length === 0) return labelFor("select");
      if (draftConditions.length === 1) return draftConditions[0];
      return `${draftConditions.length} conditions`;
    }
    return labelFor(draftMode);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [draftMode, draftConditions, modeLabels]);

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-3 mb-5">
      <div className="flex items-center gap-1.5 mb-3 px-1">
        <SlidersHorizontal size={14} className="text-slate-400" />
        <h2 className="text-xs font-semibold uppercase tracking-wide text-slate-500">
          Chronic Conditions and Patient Segmentation
        </h2>
      </div>

      <div className="flex items-start justify-between gap-3 flex-wrap">
        <div className="flex items-start gap-2 flex-wrap flex-1 min-w-0">
          {/* ── Condition dropdown ──────────────────────────────────── */}
          <div className="relative" ref={conditionsRef}>
            <button
              onClick={() => setConditionsOpen((v) => !v)}
              className={`flex items-center justify-between gap-2 pr-3 pl-4 py-2 rounded-lg border text-sm font-medium bg-white hover:bg-slate-50 focus:outline-none cursor-pointer min-w-[240px] transition-colors ${conditionsChanged ? "border-teal-400 text-teal-700 ring-1 ring-teal-100" : "border-slate-200 text-slate-700"}`}
            >
              <span className="flex items-center gap-2">
                {conditionsTriggerLabel}
                {conditionsChanged && (
                  <span className="h-1.5 w-1.5 rounded-full bg-teal-500" />
                )}
              </span>
              <ChevronDown
                size={14}
                className={`text-slate-400 transition-transform ${conditionsOpen ? "rotate-180" : ""}`}
              />
            </button>

            {conditionsOpen && (
              <div className="absolute top-full left-0 mt-1.5 z-40 w-[340px] bg-white border border-slate-200 rounded-lg shadow-xl overflow-hidden">
                <div className="flex items-center justify-between px-3 py-2 border-b border-slate-100 bg-slate-50">
                  <span className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
                    Filter by condition
                  </span>
                  <span className="group relative inline-flex">
                    <HelpCircle
                      size={12}
                      className="text-slate-400 hover:text-slate-600 cursor-help"
                    />
                    <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute right-0 top-full mt-1.5 z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
                      {TOOLTIP_CONDITIONS}
                    </span>
                  </span>
                </div>

                {/* Mode radios — rendered in the order passed via `modes` */}
                <div className="p-2 space-y-1">
                  {effectiveModes.map((m) => {
                    const active = draftMode === m;
                    const count = countFor(m);
                    const label = labelFor(m);
                    const rightHint =
                      m === "select"
                        ? draftMode === "select" && draftConditions.length > 0
                          ? `${draftConditions.length} picked`
                          : "pick below"
                        : count !== null
                          ? fmt.format(count)
                          : "";
                    return (
                      <button
                        key={m}
                        onClick={() => pickMode(m)}
                        className={`w-full flex items-center gap-2.5 px-2.5 py-2 text-xs font-medium rounded-md transition-colors text-left ${active ? "bg-teal-50 text-teal-900" : "hover:bg-slate-50 text-slate-700"}`}
                      >
                        <span
                          className={`h-4 w-4 rounded-full border-2 flex items-center justify-center shrink-0 ${active ? "border-teal-500" : "border-slate-300"}`}
                        >
                          {active && (
                            <span className="h-2 w-2 rounded-full bg-teal-500" />
                          )}
                        </span>
                        <span className="flex-1">{label}</span>
                        <span
                          className={`text-[10px] tabular-nums ${m === "select" ? "text-slate-400" : "text-slate-500"}`}
                        >
                          {rightHint}
                        </span>
                      </button>
                    );
                  })}
                </div>

                <div className="border-t border-slate-100" />

                {/* Condition checkbox list */}
                <div className="max-h-[280px] overflow-y-auto py-1">
                  {conditions.map((c) => {
                    const checked =
                      draftMode === "select" && draftConditions.includes(c.name);
                    // Dim checkboxes when not in select mode
                    const dimmed = draftMode !== "select";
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
                        <span
                          className={`flex-1 ${checked ? "text-teal-900 font-medium" : dimmed ? "text-slate-500" : "text-slate-700"}`}
                        >
                          {c.name}
                        </span>
                        <span
                          className={`text-[10px] tabular-nums ${dimmed ? "text-slate-400" : "text-slate-500"}`}
                        >
                          {fmt.format(c.patients)}
                        </span>
                      </button>
                    );
                  })}
                </div>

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

          {/* ── Segmentation dropdown ───────────────────────────────── */}
          <div className="relative" ref={segmentsRef}>
            <button
              onClick={() => setSegmentsOpen((v) => !v)}
              className={`flex items-center gap-2 pr-3 pl-3.5 py-2 rounded-lg border text-sm font-medium bg-white hover:bg-slate-50 focus:outline-none cursor-pointer transition-colors ${segmentsChanged ? "border-teal-400 text-teal-700 ring-1 ring-teal-100" : "border-slate-200 text-slate-700"}`}
            >
              <SlidersHorizontal
                size={14}
                className={segmentsChanged ? "text-teal-600" : "text-slate-500"}
              />
              <span>Segmentation</span>
              {draftActiveSegmentCount > 0 && (
                <span
                  className={`text-[10px] font-bold px-1.5 py-0.5 rounded-full tabular-nums ${segmentsChanged ? "bg-teal-500 text-white" : "bg-slate-200 text-slate-700"}`}
                >
                  {draftActiveSegmentCount}
                </span>
              )}
              {segmentsChanged && draftActiveSegmentCount === 0 && (
                <span className="h-1.5 w-1.5 rounded-full bg-teal-500" />
              )}
              <ChevronDown
                size={14}
                className={`text-slate-400 transition-transform ${segmentsOpen ? "rotate-180" : ""}`}
              />
            </button>

            {segmentsOpen && (
              <div className="absolute top-full left-0 mt-1.5 z-40 w-[380px] bg-white border border-slate-200 rounded-lg shadow-xl overflow-hidden">
                <div className="flex items-center justify-between px-3 py-2 border-b border-slate-100 bg-slate-50">
                  <span className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
                    Segment patients by
                  </span>
                  <span className="group relative inline-flex">
                    <HelpCircle
                      size={12}
                      className="text-slate-400 hover:text-slate-600 cursor-help"
                    />
                    <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute right-0 top-full mt-1.5 z-50 w-64 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
                      {TOOLTIP_SEGMENTS}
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
                        {seg.multi
                          ? seg.options.map((opt) => {
                            const arr = Array.isArray(draftSegments[seg.key])
                              ? (draftSegments[seg.key] as string[])
                              : [];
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
                          : seg.options.map((opt) => {
                            const isActive = draftSegments[seg.key] === opt;
                            const isDefault = defaultSegments[seg.key] === opt;
                            return (
                              <button
                                key={opt}
                                onClick={() => setSingleSegment(seg.key, opt)}
                                className={`text-[11px] px-2.5 py-1 rounded-md border transition-colors font-medium flex items-center gap-1.5 ${isActive ? "bg-teal-500 text-white border-teal-500" : "bg-white border-slate-200 text-slate-700 hover:bg-slate-50"}`}
                              >
                                {isActive && <Check size={10} />}
                                <span>{opt}</span>
                                {isDefault && (
                                  <span className={`text-[8px] font-semibold tracking-wide uppercase ${isActive ? "text-white/90" : "text-slate-500"}`}>
                                    Default
                                  </span>
                                )}
                              </button>
                            );
                          })}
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

          {/* Chips */}
          {draftMode === "select" && draftConditions.length > 0 && (
            <div className="flex items-center gap-1.5 flex-wrap">
              {draftConditions.map((name) => {
                const pending =
                  appliedMode !== "select" || !appliedConditions.includes(name);
                return (
                  <span
                    key={name}
                    className={`inline-flex items-center gap-1.5 pl-2.5 pr-1 py-1 rounded-full border text-xs font-medium transition-colors ${pending ? "bg-white border-dashed border-teal-300 text-teal-600" : "bg-teal-50 border-teal-200 text-teal-700"}`}
                  >
                    {name}
                    <button
                      onClick={() => removeConditionChip(name)}
                      className="h-4 w-4 rounded-full hover:bg-teal-200 flex items-center justify-center transition-colors"
                      aria-label={`Remove ${name}`}
                    >
                      <X size={11} />
                    </button>
                  </span>
                );
              })}
            </div>
          )}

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
                    className={`inline-flex items-center gap-1.5 pl-2 pr-1 py-1 rounded-md border text-[11px] font-medium transition-colors ${pending ? "bg-white border-dashed border-slate-300" : "bg-slate-100 border-slate-200 text-slate-700"}`}
                  >
                    <span className="text-slate-500">{chip.label}:</span>
                    <span className="font-semibold text-slate-800">{chip.value}</span>
                    <button
                      onClick={() => removeSegmentChip(chip.key, chip.value)}
                      className="h-4 w-4 rounded-full hover:bg-slate-300 flex items-center justify-center transition-colors"
                      aria-label={`Remove ${chip.label} ${chip.value}`}
                    >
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
            <button
              onClick={discardDraftChanges}
              className="text-[11px] font-medium text-slate-500 hover:text-slate-700 px-2 py-1.5"
            >
              Discard changes
            </button>
          )}
          <button
            onClick={resetAll}
            disabled={
              appliedMode === effectiveDefaultMode &&
              activeSegmentChips.length === 0 &&
              !hasUnsavedChanges
            }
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
              <span className="bg-white/25 text-[10px] font-bold px-1.5 py-0.5 rounded-full">
                {pendingChangesCount}
              </span>
            )}
          </button>
        </div>
      </div>
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Severity badge + dynamic insight/action card (mirrors ChronicConditionsPage)
// ─────────────────────────────────────────────────────────────────────────────

type Severity = "HIGH" | "MEDIUM" | "LOW";

interface DynamicItem {
  title: string;
  description: string;
  severity: Severity;
  icon: React.ComponentType<{ size?: number; className?: string }>;
  iconBg: string;
  iconColor: string;
}

const severityStyles: Record<Severity, { bg: string; text: string }> = {
  HIGH: { bg: "bg-rose-50", text: "text-rose-600" },
  MEDIUM: { bg: "bg-amber-50", text: "text-amber-700" },
  LOW: { bg: "bg-slate-100", text: "text-slate-600" },
};

const SeverityBadge: React.FC<{ severity: Severity }> = ({ severity }) => {
  const s = severityStyles[severity];
  return (
    <span
      className={`inline-flex items-center px-1.5 py-0.5 rounded text-[9px] font-bold uppercase tracking-wide ${s.bg} ${s.text}`}
    >
      {severity}
    </span>
  );
};

const DynamicCard: React.FC<{ item: DynamicItem }> = ({ item }) => {
  const Icon = item.icon;
  return (
    <div className="border border-slate-200 rounded-lg p-3 hover:border-slate-300 hover:bg-slate-50/50 transition-colors flex items-start gap-3">
      <div
        className={`h-8 w-8 rounded-lg ${item.iconBg} flex items-center justify-center shrink-0`}
      >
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

const CardTitleWithInfo: React.FC<{
  title: string;
  subtitle?: string;
  tooltip: string;
  icon?: React.ReactNode;
  iconBg?: string;
}> = ({ title, subtitle, tooltip, icon, iconBg }) => (
  <div className="flex items-start gap-2 mb-4">
    {icon && (
      <div
        className={`h-8 w-8 rounded-lg ${iconBg ?? "bg-slate-50"} flex items-center justify-center shrink-0`}
      >
        {icon}
      </div>
    )}
    <div className="flex-1">
      <h3 className="text-sm font-semibold text-slate-900 flex items-center gap-1.5">
        {title}
        <span className="group relative inline-flex">
          <HelpCircle
            size={12}
            className="text-slate-400 hover:text-slate-600 cursor-help"
          />
          <span className="invisible group-hover:visible opacity-0 group-hover:opacity-100 transition-opacity absolute left-1/2 -translate-x-1/2 top-full mt-1.5 z-50 w-72 px-3 py-2 bg-slate-900 text-white text-[11px] font-normal leading-relaxed rounded-lg shadow-lg pointer-events-none">
            {tooltip}
            <span className="absolute -top-1 left-1/2 -translate-x-1/2 w-2 h-2 bg-slate-900 rotate-45" />
          </span>
        </span>
      </h3>
      {subtitle && (
        <p className="text-[11px] text-slate-500 mt-0.5 leading-relaxed">{subtitle}</p>
      )}
    </div>
  </div>
);

// ─── Top Insights + Recommended Actions content ─────────────────────────────

const defaultTopInsights: DynamicItem[] = [
  {
    title: "Messaging Represents the Largest Conversion Opportunity – HIGH",
    description:
      "Messaging converts at 54.7%, well below the 73.2% average, indicating patient communication friction.",
    severity: "HIGH",
    icon: FlaskConical,
    iconBg: "bg-emerald-50",
    iconColor: "text-emerald-600",
  },
  {
    title: "Appointment Booking Remains High Volume but Moderate Conversion – HIGH",
    description:
      "Appointment journeys involve 3,612 patients but convert below average, indicating booking friction.",
    severity: "HIGH",
    icon: Pill,
    iconBg: "bg-blue-50",
    iconColor: "text-blue-500",
  },
  {
    title: "Health Records and Lab Results Remain Core Engagement Drivers",
    description:
      "Lab-result journeys involve 4,820 patients, making clinical-information access the largest engagement driver.",
    severity: "HIGH",
    icon: MessageCircle,
    iconBg: "bg-amber-50",
    iconColor: "text-amber-500",
  },
  {
    title: "Telehealth Drives Deepest Engagement",
    description:
      "Telehealth has the longest sessions at 22m 04s while maintaining strong 82.1% conversion.",
    severity: "MEDIUM",
    icon: Video,
    iconBg: "bg-teal-50",
    iconColor: "text-teal-600",
  },
  {
    title: "High-Conversion Journeys Are Not Always Highest Impact ",
    description:
      "Telehealth has the longest sessions at 22m 04s while maintaining strong 82.1% conversion.",
    severity: "MEDIUM",
    icon: UserCheck,
    iconBg: "bg-violet-50",
    iconColor: "text-violet-500",
  },
];

const defaultRecommendedActions: DynamicItem[] = [
  {
    title: "Improve Messaging Engagement",
    description:
      "Review messaging workflows, response expectations and notification mechanisms to improve completion rates.",
    severity: "HIGH",
    icon: FlaskConical,
    iconBg: "bg-emerald-50",
    iconColor: "text-emerald-600",
  },
  {
    title: "Simplify Appointment Scheduling",
    description:
      "Review provider selection, appointment availability and booking steps to reduce abandonment.",
    severity: "HIGH",
    icon: Pill,
    iconBg: "bg-blue-50",
    iconColor: "text-blue-500",
  },
  {
    title: "Promote Follow-Up Actions from Lab Results",
    description:
      "Encourage appointment booking, care-plan review and patient follow-up from laboratory-results workflows.",
    severity: "HIGH",
    icon: ShieldCheck,
    iconBg: "bg-rose-50",
    iconColor: "text-rose-500",
  },
  {
    title: "Expand Suitable Telehealth Pathways ",
    description:
      "Identify patient groups that could benefit from telehealth, given strong conversion and engagement.",
    severity: "MEDIUM",
    icon: MessageCircle,
    iconBg: "bg-amber-50",
    iconColor: "text-amber-500",
  },
  {
    title: "Introduce Targeted Journey Monitoring",
    description:
      "Monitor conversion across high-volume journeys to identify emerging engagement bottlenecks.",
    severity: "MEDIUM",
    icon: Video,
    iconBg: "bg-teal-50",
    iconColor: "text-teal-600",
  },
];

const specialMale50PlusCholesterolTopInsights: DynamicItem[] = [
  {
    title: "Laboratory Monitoring and Health Records Dominate Engagement",
    description:
      "Lab-result journeys are the largest cohort, reflecting ongoing monitoring needs in chronic-condition management.",
    severity: "HIGH",
    icon: FlaskConical,
    iconBg: "bg-emerald-50",
    iconColor: "text-emerald-600",
  },
  {
    title: "Prescription Management Plays a Larger Role",
    description:
      "Prescription-refill journeys represent a larger activity share than in the broader population.",
    severity: "HIGH",
    icon: Pill,
    iconBg: "bg-blue-50",
    iconColor: "text-blue-500",
  },
  {
    title: "Messaging Remains the Lowest-Performing Journey",
    description:
      "Messaging converts at 50.3%, the lowest rate in this cohort.",
    severity: "HIGH",
    icon: MessageCircle,
    iconBg: "bg-amber-50",
    iconColor: "text-amber-500",
  },
  {
    title: "Telehealth Maintains Strong Performance",
    description:
      "Telehealth maintains 75.5% conversion and extended engagement at 22m 04s.",
    severity: "MEDIUM",
    icon: Video,
    iconBg: "bg-teal-50",
    iconColor: "text-teal-600",
  },
  {
    title: "Profile Management Shows Limited Strategic Impact",
    description:
      "Profile workflows convert well at 84% but represent a small patient population.",
    severity: "MEDIUM",
    icon: UserCheck,
    iconBg: "bg-violet-50",
    iconColor: "text-violet-500",
  },
];

const specialMale50PlusCholesterolRecommendedActions: DynamicItem[] = [
  {
    title: "Strengthen Laboratory Result Follow-Up",
    description:
      "Provide clearer pathways from laboratory results to appointments, care-plan reviews and medication actions.",
    severity: "HIGH",
    icon: FlaskConical,
    iconBg: "bg-emerald-50",
    iconColor: "text-emerald-600",
  },
  {
    title: "Enhance Medication-Adherence Support",
    description:
      "Expand refill reminders, prescription notifications and adherence interventions for cardiovascular-risk patients.",
    severity: "HIGH",
    icon: Pill,
    iconBg: "bg-blue-50",
    iconColor: "text-blue-500",
  },
  {
    title: "Prioritise Preventive Care Outreach",
    description:
      "Identify patients who may benefit from proactive reviews, screening and cardiovascular-risk management.",
    severity: "HIGH",
    icon: ShieldCheck,
    iconBg: "bg-rose-50",
    iconColor: "text-rose-500",
  },
  {
    title: "Reduce Dependence on Messaging as a Primary Channel",
    description:
      "Guide patients towards appointments, telehealth consultations and structured care pathways.",
    severity: "MEDIUM",
    icon: MessageCircle,
    iconBg: "bg-amber-50",
    iconColor: "text-amber-500",
  },
  {
    title: "Increase Telehealth Adoption for Suitable Patients",
    description:
      "Promote telehealth for routine reviews and chronic-condition management where clinically appropriate.",
    severity: "MEDIUM",
    icon: Video,
    iconBg: "bg-teal-50",
    iconColor: "text-teal-600",
  },
];

const TOOLTIP_TOP_INSIGHTS =
  "AI-detected findings for the selected cohort. Severity indicates impact: HIGH items have the strongest signal and warrant earliest attention.";
const TOOLTIP_RECOMMENDED_ACTIONS =
  "Operational interventions generated from the cohort's journey behaviour. HIGH severity items should be prioritised. Updates as you change conditions and segments.";

// ─────────────────────────────────────────────────────────────────────────────
// Filter config — shared shape with the Chronic Conditions page.
// In production this would come from a single config module imported by both.
// ─────────────────────────────────────────────────────────────────────────────

const filterConditions: ConditionDef[] = [
  { name: "Obesity", patients: 2029 },
  { name: "Hypertension", patients: 1836 },
  { name: "Diabetes Type 2", patients: 1546 },
  { name: "High Cholesterol", patients: 1353 },
  { name: "Heart Disease", patients: 870 },
  { name: "Arthritis", patients: 773 },
  { name: "Depression", patients: 676 },
  { name: "Asthma", patients: 580 },
  { name: "Chronic Kidney Disease", patients: 387 },
  { name: "COPD", patients: 290 },
];

const TOTAL_CHRONIC = filterConditions.reduce((s, c) => s + c.patients, 0); // 10,340

// Full patient base = chronic + non-chronic.
// The Patient Journey filter bar's "All Patients" radio uses this number.
const FULL_POPULATION = 16758;
const NON_CHRONIC = FULL_POPULATION - TOTAL_CHRONIC; // 6,418

const filterSegmentDefs: SegmentDef[] = [
  { key: "age", label: "Age Band", options: ["18–34", "35–49", "50–64", "65+"], multi: true },
  { key: "sex", label: "Sex", options: ["All", "Female", "Male"] },
  { key: "region", label: "Region", options: ["All", "Central", "Western", "Eastern"] },
  { key: "period", label: "Time Period", options: ["Last 30 days", "Last 90 days", "Last 12 months", "All time"] },
];

const DEFAULT_SEGMENTS: Record<string, string | string[]> = {
  age: [],
  sex: "All",
  region: "All",
  period: "Last 90 days",
};

// Multipliers used to scale cohort/conversion numbers when filters are active.
// In production these come from real backend queries; here they let the UI
// react meaningfully to filter changes.
const ageMul: Record<string, number> = {
  "18–34": 0.12,
  "35–49": 0.24,
  "50–64": 0.36,
  "65+": 0.28,
};
const sexMul: Record<string, number> = { Female: 0.54, Male: 0.46 };
const regionMul: Record<string, number> = {
  Central: 0.34,
  Western: 0.28,
  Eastern: 0.18,
};

// ─── Step style registry — icon + color theme per step name ─────────────────

interface StepStyle {
  icon: LucideIcon;
  bg: string;
  text: string;
  border: string;
}

const stepStyles: Record<string, StepStyle> = {
  login: { icon: Lock, bg: "bg-blue-50", text: "text-blue-700", border: "border-blue-200" },
  logout: { icon: LogOut, bg: "bg-rose-50", text: "text-rose-700", border: "border-rose-200" },
  dashboard: { icon: ClipboardList, bg: "bg-emerald-50", text: "text-emerald-700", border: "border-violet-200" },
  profile: { icon: UserCheck, bg: "bg-violet-50", text: "text-violet-700", border: "border-violet-200" },
  "health records": { icon: ClipboardList, bg: "bg-violet-50", text: "text-violet-700", border: "border-violet-200" },
  "lab results": { icon: FlaskConical, bg: "bg-emerald-50", text: "text-emerald-700", border: "border-emerald-200" },
  "view lab results": { icon: FlaskConical, bg: "bg-emerald-50", text: "text-emerald-700", border: "border-emerald-200" },
  "download pdf": { icon: Download, bg: "bg-amber-50", text: "text-slate-700", border: "border-slate-300" },
  appointments: { icon: CalendarCheck, bg: "bg-amber-50", text: "text-amber-700", border: "border-amber-200" },
  "book new": { icon: CalendarCheck, bg: "bg-purple-50", text: "text-purple-700", border: "border-amber-200" },
  "select provider": { icon: Stethoscope, bg: "bg-amber-50", text: "text-amber-700", border: "border-amber-200" },
  confirm: { icon: CheckSquare, bg: "bg-rose-50", text: "text-rose-700", border: "border-emerald-200" },
  notifications: { icon: Bell, bg: "bg-sky-50", text: "text-sky-700", border: "border-sky-200" },
  "previsit action": { icon: FileEdit, bg: "bg-rose-50", text: "text-rose-700", border: "border-rose-200" },
  "previsit actions": { icon: FileEdit, bg: "bg-rose-50", text: "text-rose-700", border: "border-rose-200" },
  "complete form": { icon: FileText, bg: "bg-blue-50", text: "text-blue-700", border: "border-blue-200" },
  "edit info": { icon: FileEdit, bg: "bg-blue-50", text: "text-blue-700", border: "border-blue-200" },
  save: { icon: CheckSquare, bg: "bg-emerald-50", text: "text-emerald-700", border: "border-emerald-200" },
  telehealth: { icon: Video, bg: "bg-teal-50", text: "text-teal-700", border: "border-teal-200" },
  "join call": { icon: Video, bg: "bg-rose-50", text: "text-rose-700", border: "border-rose-200" },
  "postvisit summary": { icon: CheckSquare, bg: "bg-blue-50", text: "text-blue-700", border: "border-blue-200" },
  "postvisit actions": { icon: CheckSquare, bg: "bg-emerald-50", text: "text-emerald-700", border: "border-emerald-200" },
  messaging: { icon: MessageCircle, bg: "bg-purple-50", text: "text-purple-700", border: "border-purple-200" },
  "new message": { icon: MessageCircle, bg: "bg-blue-50", text: "text-blue-700", border: "border-blue-200" },
  send: { icon: Send, bg: "bg-amber-50", text: "text-amber-700", border: "border-amber-200" },
  "secure messaging": { icon: MessageCircle, bg: "bg-emerald-50", text: "text-emerald-700", border: "border-emerald-200" },
  prescriptions: { icon: Pill, bg: "bg-amber-50", text: "text-amber-700", border: "border-amber-200" },
  "request refill": { icon: Pill, bg: "bg-fuchsia-50", text: "text-fuchsia-700", border: "border-fuchsia-200" },
  medications: { icon: Pill, bg: "bg-emerald-50", text: "text-emerald-700", border: "border-emerald-200" },
  "view medications": { icon: Pill, bg: "bg-rose-50", text: "text-rose-700", border: "border-rose-200" },
  "prescription management": { icon: Pill, bg: "bg-orange-50", text: "text-orange-700", border: "border-orange-200" },
  "billing & payments": { icon: CreditCard, bg: "bg-yellow-50", text: "text-yellow-700", border: "border-yellow-200" },
};

const defaultStyle: StepStyle = {
  icon: ClipboardList,
  bg: "bg-slate-100",
  text: "text-slate-700",
  border: "border-slate-200",
};

const styleFor = (label: string): StepStyle =>
  stepStyles[String(label ?? "").toLowerCase().trim()] ?? defaultStyle;

// ─── Helper: compute cohort scale factor from applied filters ───────────────

const cohortScaleFor = (f: FilterState | null): number => {
  if (!f) return 1;
  let scale = 1;

  // Condition-mode scope. The base hook returns metrics for ALL patients;
  // each non-"all" mode narrows from that base.
  if (f.mode === "all") {
    // No condition narrowing.
  } else if (f.mode === "none") {
    scale *= NON_CHRONIC / FULL_POPULATION;
  } else if (f.mode === "any") {
    scale *= TOTAL_CHRONIC / FULL_POPULATION;
  } else if (f.mode === "select") {
    if (f.conditions.length === 0) return 0; // empty state — caller handles
    const pickedPatients = filterConditions
      .filter((c) => f.conditions.includes(c.name))
      .reduce((s, c) => s + c.patients, 0);
    scale *= pickedPatients / FULL_POPULATION;
  }

  // Sex
  const sex = f.segments.sex;
  if (typeof sex === "string" && sex !== "All" && sexMul[sex]) {
    scale *= sexMul[sex];
  }
  // Age
  const age = f.segments.age;
  if (Array.isArray(age) && age.length > 0) {
    scale *= age.reduce((acc, a) => acc + (ageMul[a] ?? 0), 0);
  }
  // Region
  const region = f.segments.region;
  if (typeof region === "string" && region !== "All" && regionMul[region]) {
    scale *= regionMul[region];
  }
  return Math.max(0, scale);
};

const hasActiveFilters = (f: FilterState | null): boolean => {
  if (!f) return false;
  // Any mode other than the page default ("all") = active filter
  if (f.mode !== "all") return true;
  const sex = f.segments.sex;
  if (typeof sex === "string" && sex !== "All") return true;
  const age = f.segments.age;
  if (Array.isArray(age) && age.length > 0) return true;
  const region = f.segments.region;
  if (typeof region === "string" && region !== "All") return true;
  return false;
};

// ─── Component ─────────────────────────────────────────────────────────────

const UserPathPage: React.FC = () => {
  const [selectedFilter, setSelectedFilter] = useState<"all" | "high" | "low">("all");
  const [appliedFilters, setAppliedFilters] = useState<FilterState | null>(null);
  // Bumping this key remounts the filter bar to clear all its internal state.
  const [filterBarKey, setFilterBarKey] = useState(0);

  const { journeys, metrics, loading, error, formatDuration } = useUserJourneys();

  // ── Cohort scaling derived from applied filters ──────────────────────────
  const scale = cohortScaleFor(appliedFilters);
  const isEmptyCohort = appliedFilters?.mode === "select" && appliedFilters.conditions.length === 0;
  const segmentActive = hasActiveFilters(appliedFilters);

  // Active segment banner labels
  const activeSegmentLabels = useMemo(() => {
    if (!appliedFilters) return [] as string[];
    const labels: string[] = [];
    const sex = appliedFilters.segments.sex;
    if (typeof sex === "string" && sex !== "All") labels.push(sex);
    const age = appliedFilters.segments.age;
    if (Array.isArray(age) && age.length > 0) {
      labels.push(age.length === 1 ? `Age ${age[0]}` : `Age ${age.join(", ")}`);
    }
    const region = appliedFilters.segments.region;
    if (typeof region === "string" && region !== "All") labels.push(region);
    if (appliedFilters.mode === "any") {
      labels.push("Any Chronic Condition");
    } else if (appliedFilters.mode === "none") {
      labels.push("No Chronic Conditions");
    } else if (appliedFilters.mode === "select") {
      if (appliedFilters.conditions.length === 1)
        labels.push(appliedFilters.conditions[0]);
      else if (appliedFilters.conditions.length > 1)
        labels.push(`${appliedFilters.conditions.length} conditions`);
    }
    return labels;
  }, [appliedFilters]);

  // Scaled journeys for display
  const scaledJourneys = useMemo(
    () =>
      journeys.map((j) => ({
        ...j,
        users: Math.max(0, Math.round(Number(j.users) * scale)),
        // Conversion shifts slightly with segment (high-risk segments convert lower)
        conversion_rate: +(
          Number(j.conversion_rate) * (segmentActive ? 0.92 : 1)
        ).toFixed(1),
      })),
    [journeys, scale, segmentActive],
  );

  const scaledMetrics = useMemo(
    () => ({
      totalPaths: metrics.totalPaths,
      totalUsers: Math.max(0, Math.round(metrics.totalUsers * scale)),
      avgConversion: +(metrics.avgConversion * (segmentActive ? 0.92 : 1)).toFixed(1),
      avgDurationLabel: metrics.avgDurationLabel,
    }),
    [metrics, scale, segmentActive],
  );

  const clearSegment = () => {
    setAppliedFilters(null);
    setFilterBarKey((k) => k + 1); // remount the bar so it resets internal state
  };

  const hasMale50PlusHighCholesterolFilter = useMemo(() => {
    if (!appliedFilters) return false;
    const sex = appliedFilters.segments.sex;
    const age = appliedFilters.segments.age;
    const ageMatch = Array.isArray(age)
      ? age.some((a) => a === "50–64" || a === "65+")
      : age === "50–64" || age === "65+";
    const conditionMatch = appliedFilters.conditions.includes("High Cholesterol");
    return sex === "Male" && ageMatch && conditionMatch;
  }, [appliedFilters]);

  const topInsights = hasMale50PlusHighCholesterolFilter
    ? specialMale50PlusCholesterolTopInsights
    : defaultTopInsights;

  const recommendedActions = hasMale50PlusHighCholesterolFilter
    ? specialMale50PlusCholesterolRecommendedActions
    : defaultRecommendedActions;

  // ── Loading / error / empty (data layer) ─────────────────────────────────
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
          <div className="text-sm font-semibold text-red-700">Unable to load user paths</div>
          <div className="text-xs text-red-600 mt-0.5">{error}</div>
        </div>
      </div>
    );
  }

  if (!journeys.length) {
    return (
      <div className="bg-white border border-slate-200 rounded-xl p-8 text-center">
        <GitBranch className="mx-auto text-slate-400 mb-2" size={24} />
        <div className="text-sm font-medium text-slate-700">No user paths available</div>
        <div className="text-xs text-slate-500 mt-1">
          Journey data will appear once tracked in the database.
        </div>
      </div>
    );
  }

  const filtered = scaledJourneys.filter((p) => {
    const conv = Number(p.conversion_rate);
    if (selectedFilter === "high") return conv >= 70;
    if (selectedFilter === "low") return conv < 70;
    return true;
  });

  return (
    <div>
      {/* ── Shared filter bar at top ─────────────────────────────────── */}
      <ChronicSegmentFilterBar
        key={filterBarKey}
        conditions={filterConditions}
        segmentDefs={filterSegmentDefs}
        defaultSegments={DEFAULT_SEGMENTS}
        totalPopulation={TOTAL_CHRONIC}
        modes={["all", "none", "any", "select"]}
        defaultMode="all"
        modeCounts={{
          all: FULL_POPULATION,
          none: NON_CHRONIC,
          any: TOTAL_CHRONIC,
        }}
        onApply={setAppliedFilters}
      />

      {/* ── Active Segment banner (matches screenshot) ─────────────── */}
      {segmentActive && (
        <div className="bg-white border border-slate-200 rounded-xl p-3 mb-5 flex items-center justify-between gap-3 flex-wrap">
          <div className="flex items-center gap-3 min-w-0">
            <div className="h-9 w-9 rounded-full bg-emerald-50 flex items-center justify-center shrink-0">
              <Filter size={16} className="text-emerald-600" />
            </div>
            <div className="min-w-0">
              <div className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
                Active Segment
              </div>
              <div className="text-sm text-slate-700 mt-0.5 truncate">
                {activeSegmentLabels.map((l, i) => (
                  <React.Fragment key={l}>
                    {i > 0 && <span className="text-slate-300 mx-1.5">•</span>}
                    <span className="font-semibold text-slate-900">{l}</span>
                  </React.Fragment>
                ))}
              </div>
            </div>
          </div>
          <button
            onClick={clearSegment}
            className="inline-flex items-center gap-1.5 text-xs font-medium text-slate-600 hover:text-slate-900 px-2.5 py-1.5 rounded-md border border-slate-200 bg-white hover:bg-slate-50 transition-colors"
          >
            <X size={12} />
            Clear Segment
          </button>
        </div>
      )}

      {/* ── Empty cohort state (Select mode + no conditions picked) ─ */}
      {isEmptyCohort ? (
        <div className="bg-white rounded-xl border border-slate-200 p-12 flex flex-col items-center justify-center text-center min-h-[300px]">
          <div className="h-14 w-14 rounded-full bg-teal-50 flex items-center justify-center mb-3">
            <Filter size={24} className="text-teal-500" />
          </div>
          <h2 className="text-base font-semibold text-slate-900 mb-1">
            Pick at least one chronic condition
          </h2>
          <p className="text-xs text-slate-500 max-w-sm">
            You're in <span className="font-semibold">Select Chronic Condition</span> mode but haven't picked any. Choose one from the filter bar or switch back to <span className="font-semibold">All Patients</span>.
          </p>
        </div>
      ) : (
        <>
          {/* ── Metric cards ─────────────────────────────────────────── */}
          <div className="grid grid-cols-1 md:grid-cols-4 gap-4 mb-5">
            <MetricCard
              label="Total Patient Journeys Tracked"
              icon={GitBranch}
              value={scaledMetrics.totalPaths}
              sub="Unique reconstructed journeys"
            />
            <MetricCard
              label="Patients Analyzed"
              icon={Users}
              value={scaledMetrics.totalUsers.toLocaleString()}
              sub={
                segmentActive
                  ? `${((scaledMetrics.totalUsers / Math.max(1, metrics.totalUsers)) * 100).toFixed(1)}% of active patients`
                  : "Live from database"
              }
              subColor={segmentActive ? "text-slate-500" : "text-emerald-600"}
            />
            <MetricCard
              label="Avg Conversion"
              icon={TrendingUp}
              value={`${scaledMetrics.avgConversion}%`}
              sub="Across all paths"
            />
            <MetricCard
              label="Avg Session"
              icon={Clock}
              value={scaledMetrics.avgDurationLabel}
              sub="Mean across paths"
            />
          </div>

          {/* ── Two-column: Journeys + Insights ─────────────────────── */}
          <div className="grid grid-cols-1 lg:grid-cols-[60%_40%] gap-5">
            {/* Reconstructed Journeys */}
            <div className="bg-white rounded-xl border border-slate-200 p-5">
              <div className="flex items-center justify-between flex-wrap gap-3 mb-4">
                <div>
                  <h3 className="text-base font-semibold text-slate-900">
                    Reconstructed Journeys
                  </h3>
                  <p className="text-xs text-slate-500 mt-0.5">
                    End-to-end paths patients take through Malafi
                  </p>
                </div>
                <div className="flex items-center gap-2">
                  <Filter size={12} className="text-slate-400" />
                  {(["all", "high", "low"] as const).map((f) => (
                    <button
                      key={f}
                      onClick={() => setSelectedFilter(f)}
                      className={`text-xs px-3 py-1.5 rounded-lg border transition-colors ${selectedFilter === f
                          ? "bg-emerald-50 border-emerald-200 text-emerald-700 font-medium"
                          : "bg-white border-slate-200 text-slate-600 hover:bg-slate-50"
                        }`}
                    >
                      {f === "all"
                        ? "All paths"
                        : f === "high"
                          ? "High conversion"
                          : "Low conversion"}
                    </button>
                  ))}
                </div>
              </div>

              <div className="space-y-2">
                {filtered.map((p, idx) => {
                  const conv = Number(p.conversion_rate);
                  return (
                    <div
                      key={p.id}
                      className="border border-slate-200 rounded-lg p-4 hover:border-emerald-300 hover:bg-emerald-50/30 transition-colors"
                    >
                      <div className="flex items-start justify-between flex-wrap gap-3">
                        <div className="flex items-center gap-2 flex-wrap">
                          <span className="h-6 w-6 rounded-full bg-slate-100 text-slate-700 flex items-center justify-center text-xs font-semibold shrink-0">
                            {idx + 1}
                          </span>
                          {p.path_steps.map((step, si) => {
                            const style = styleFor(step);
                            const Icon = style.icon;
                            return (
                              <React.Fragment key={si}>
                                <span
                                  className={`inline-flex items-center gap-1.5 text-xs px-2.5 py-1 rounded-md border ${style.bg} ${style.text} ${style.border}`}
                                >
                                  <Icon size={12} />
                                  {step}
                                </span>
                                {si < p.path_steps.length - 1 && (
                                  <ArrowRight size={12} className="text-slate-400" />
                                )}
                              </React.Fragment>
                            );
                          })}
                        </div>
                      </div>
                      <div className="flex items-center gap-4 mt-3 pl-8 text-xs flex-wrap">
                        <div>
                          <span className="text-slate-500">Patients: </span>
                          <span className="font-semibold text-slate-800">
                            {p.users.toLocaleString()}
                          </span>
                        </div>
                        <div>
                          <span className="text-slate-500">Avg time: </span>
                          <span className="font-semibold text-slate-800">
                            {formatDuration(p.avg_duration_seconds)}
                          </span>
                        </div>
                        <div>
                          <span className="text-slate-500">Conversion: </span>
                          <span
                            className={`font-semibold ${conv >= 70 ? "text-emerald-600" : "text-amber-600"}`}
                          >
                            {conv}%
                          </span>
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>

            {/* Right column: Insights + Distribution */}
            <div className="space-y-5">
              {/* <JourneyPerformanceInsights journeys={filtered} segmentActive={segmentActive} />
              <JourneyDistribution journeys={filtered} /> */}
              <div className="grid grid-cols-1 gap-5 mt-5">
                <div className="bg-white rounded-xl border border-slate-200 p-4 h-full flex flex-col">
                  <CardTitleWithInfo
                    title="Top Insights"
                    subtitle="AI-detected findings for the selected cohort."
                    tooltip={TOOLTIP_TOP_INSIGHTS}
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
                    title="Recommended Actions"
                    subtitle="Operational interventions generated from journey behaviour."
                    tooltip={TOOLTIP_RECOMMENDED_ACTIONS}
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
            </div>
          </div>

          {/* ═════════════════════════════════════════════════════════════
              TOP INSIGHTS + RECOMMENDED ACTIONS — style-matched to
              the Chronic Conditions page
              ═════════════════════════════════════════════════════════════ */}

        </>
      )}
    </div>
  );
};

// ─────────────────────────────────────────────────────────────────────────────
// Sub-components
// ─────────────────────────────────────────────────────────────────────────────

const MetricCard: React.FC<{
  label: string;
  icon: LucideIcon;
  value: React.ReactNode;
  sub: string;
  subColor?: string;
}> = ({ label, icon: Icon, value, sub, subColor = "text-slate-500" }) => (
  <div className="bg-white rounded-xl border border-slate-200 p-4">
    <div className="flex items-center justify-between">
      <span className="text-xs font-medium text-slate-500">{label}</span>
      <Icon size={14} className="text-slate-400" />
    </div>
    <div className="text-2xl font-semibold text-slate-900 mt-1.5">{value}</div>
    <div className={`text-[11px] mt-1 ${subColor}`}>{sub}</div>
  </div>
);

const JourneyPerformanceInsights: React.FC<{
  journeys: { path_steps: string[]; users: number; conversion_rate: number }[];
  segmentActive: boolean;
}> = ({ journeys, segmentActive }) => {
  const best = useMemo(() => {
    if (journeys.length === 0) return null;
    return journeys.reduce((acc, j) =>
      Number(j.conversion_rate) > Number(acc.conversion_rate) ? j : acc,
    );
  }, [journeys]);

  const worst = useMemo(() => {
    if (journeys.length === 0) return null;
    return journeys.reduce((acc, j) =>
      Number(j.conversion_rate) < Number(acc.conversion_rate) ? j : acc,
    );
  }, [journeys]);

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <div className="flex items-center gap-2 mb-3">
        <h3 className="text-base font-semibold text-slate-900">Journey Performance Insights</h3>
      </div>

      <div className="space-y-2.5">
        {best && (
          <div className="border border-emerald-100 bg-emerald-50/50 rounded-lg p-3 flex items-start gap-3">
            <div className="h-8 w-8 rounded-lg bg-emerald-100 flex items-center justify-center shrink-0">
              <Award size={14} className="text-emerald-600" />
            </div>
            <div className="flex-1 min-w-0">
              <div className="text-xs font-semibold text-slate-900">Best Performing Journey</div>
              <p className="text-[11px] text-slate-600 mt-1 leading-relaxed">
                <span className="font-semibold">{best.path_steps.join(" → ")}</span> has the highest conversion rate at{" "}
                <span className="font-semibold text-emerald-700">{best.conversion_rate}%</span>.
              </p>
            </div>
          </div>
        )}

        {worst && (
          <div className="border border-amber-100 bg-amber-50/50 rounded-lg p-3 flex items-start gap-3">
            <div className="h-8 w-8 rounded-lg bg-amber-100 flex items-center justify-center shrink-0">
              <AlertTriangle size={14} className="text-amber-600" />
            </div>
            <div className="flex-1 min-w-0">
              <div className="text-xs font-semibold text-slate-900">Opportunity</div>
              <p className="text-[11px] text-slate-600 mt-1 leading-relaxed">
                <span className="font-semibold">{worst.path_steps[1] ?? "This journey"}</span> shows lower conversion. Consider proactive outreach and in-app guidance.
              </p>
            </div>
          </div>
        )}

        {segmentActive && best && (
          <div className="border border-violet-100 bg-violet-50/50 rounded-lg p-3 flex items-start gap-3">
            <div className="h-8 w-8 rounded-lg bg-violet-100 flex items-center justify-center shrink-0">
              <Target size={14} className="text-violet-600" />
            </div>
            <div className="flex-1 min-w-0">
              <div className="text-xs font-semibold text-slate-900">Segment Insight</div>
              <p className="text-[11px] text-slate-600 mt-1 leading-relaxed">
                This segment shows higher engagement with the top-converting journeys compared to the overall population.
              </p>
            </div>
          </div>
        )}
      </div>
    </div>
  );
};

const JourneyDistribution: React.FC<{
  journeys: { id: string | number; path_steps: string[]; users: number }[];
}> = ({ journeys }) => {
  const total = journeys.reduce((s, j) => s + Number(j.users), 0);
  const max = Math.max(1, ...journeys.map((j) => Number(j.users)));

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-base font-semibold text-slate-900 mb-3">
        Journey Distribution <span className="text-xs font-normal text-slate-500">(by Patients)</span>
      </h3>

      <div className="space-y-2.5">
        {journeys.map((j) => {
          const users = Number(j.users);
          const pct = total > 0 ? (users / total) * 100 : 0;
          const widthPct = (users / max) * 100;
          // Short label: first two steps joined
          const label = j.path_steps.slice(0, 2).join(" → ");
          return (
            <div key={j.id} className="grid grid-cols-[1fr_70px_60px] items-center gap-3">
              <span className="text-[11px] text-slate-700 truncate">{label}</span>
              <div className="h-2 bg-slate-100 rounded-full overflow-hidden">
                <div
                  className="h-full bg-emerald-500 rounded-full"
                  style={{ width: `${widthPct}%` }}
                />
              </div>
              <span className="text-[11px] text-slate-600 tabular-nums text-right">
                <span className="font-semibold text-slate-800">{users.toLocaleString()}</span>{" "}
                <span className="text-slate-400">({pct.toFixed(1)}%)</span>
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
};

export default UserPathPage;