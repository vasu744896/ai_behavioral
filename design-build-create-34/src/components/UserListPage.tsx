import React, { useMemo, useState } from "react";
import { useNavigate } from "react-router-dom";
import {
  ChevronRight,
  Calendar,
  Download,
  HelpCircle,
  Pencil,
  Search,
  SlidersHorizontal,
  Eye,
  Info,
  Users as UsersIcon,
  Target,
  ChevronDown,
  ArrowLeft,
} from "lucide-react";




interface Props {
  dateRange?: { from: Date; to: Date };
}

// ─────────────────────────────────────────────────────────────────────────────
// MOCK DATA — replace with useUserList(filters) once backend is ready.
// ─────────────────────────────────────────────────────────────────────────────

const headlineCards = [
  {
    label: "High Risk Users",
    value: "2,847",
    sub: "3.9% of total users",
    valueColor: "text-slate-900",
  },
  {
    label: "Avg. Risk Score (LightGBM)",
    value: "0.78",
    sub: "vs 0.32 overall average",
    valueColor: "text-slate-900",
  },
  // {
  //   label: "Very High Risk (≥ 0.9)",
  //   value: "642",
  //   sub: "22.6% of high risk users",
  //   valueColor: "text-rose-600",
  // },
  {
    label: "Clusters Represented",
    value: "6",
    sub: "of 8 total clusters",
    valueColor: "text-slate-900",
  },
  {
    label: "Immediate Intervention Candidates",
    value: "642",
    sub: "Very high-risk users requiring proactive outreach",
    valueColor: "text-rose-600",
  },
];

const ctaGroupColors: Record<
  string,
  { bg: string; text: string; dot: string }
> = {
  "Onboarding Nudge": {
    bg: "bg-blue-50",
    text: "text-blue-700",
    dot: "bg-blue-500",
  },
  "Setup Assistance": {
    bg: "bg-emerald-50",
    text: "text-emerald-700",
    dot: "bg-emerald-500",
  },
  "Feature Guidance": {
    bg: "bg-amber-50",
    text: "text-amber-700",
    dot: "bg-amber-500",
  },
  "Re-engagement": {
    bg: "bg-green-50",
    text: "text-green-700",
    dot: "bg-green-500",
  },
};

const clusterColors: Record<string, { bg: string; text: string }> = {
  "Cluster A": { bg: "bg-green-50", text: "text-green-700" },
  "Cluster B": { bg: "bg-emerald-50", text: "text-emerald-700" },
  "Cluster C": { bg: "bg-amber-50", text: "text-amber-700" },
  "Cluster D": { bg: "bg-blue-50", text: "text-blue-700" },
  "Cluster E": { bg: "bg-rose-50", text: "text-rose-700" },
  "Cluster F": { bg: "bg-orange-50", text: "text-orange-700" },
};

const riskBandColors: Record<string, string> = {
  "Very High": "text-rose-600",
  High: "text-orange-600",
};

const outcomeColors: Record<string, { dot: string; text: string }> = {
  "Dropped Off": { dot: "bg-rose-500", text: "text-rose-600" },
  "At Risk": { dot: "bg-amber-500", text: "text-amber-600" },
};

const users = [
  {
    id: "U-1029381",
    cluster: "Cluster A",
    clusterSub: "Early Inaction",
    score: 0.97,
    band: "Very High",
    pattern: "Signed up, no core action, no return",
    cta: "Onboarding Nudge",
    lastActive: "Apr 6, 2025",
  },
  {
    id: "U-1045562",
    cluster: "Cluster C",
    clusterSub: "Feature Seekers",
    score: 0.95,
    band: "Very High",
    pattern: "Explored features, high intent, no conversion",
    cta: "Feature Guidance",
    lastActive: "Apr 5, 2025",
  },
  {
    id: "U-1057712",
    cluster: "Cluster B",
    clusterSub: "Setup Starters",
    score: 0.94,
    band: "Very High",
    pattern: "Started setup, didn't finish",
    cta: "Setup Assistance",
    lastActive: "Apr 4, 2025",
  },
  {
    id: "U-1072210",
    cluster: "Cluster D",
    clusterSub: "Occasional Users",
    score: 0.91,
    band: "Very High",
    pattern: "Used 1-2 times, then inactive",
    cta: "Re-engagement",
    lastActive: "Apr 7, 2025",
  },
  {
    id: "U-1033412",
    cluster: "Cluster A",
    clusterSub: "Early Inaction",
    score: 0.89,
    band: "High",
    pattern: "Signed up, no core action",
    cta: "Onboarding Nudge",
    lastActive: "Apr 3, 2025",
  },
  {
    id: "U-1088871",
    cluster: "Cluster E",
    clusterSub: "Support Seekers",
    score: 0.86,
    band: "High",
    pattern: "Encountered issues, sought help, no return",
    cta: "Setup Assistance",
    lastActive: "Apr 6, 2025",
  },
  {
    id: "U-1012234",
    cluster: "Cluster B",
    clusterSub: "Setup Starters",
    score: 0.84,
    band: "High",
    pattern: "Partial setup, low engagement",
    cta: "Setup Assistance",
    lastActive: "Apr 8, 2025",
  },
  {
    id: "U-1090021",
    cluster: "Cluster F",
    clusterSub: "Price Sensitive",
    score: 0.82,
    band: "High",
    pattern: "Viewed pricing, no upgrade",
    cta: "Feature Guidance",
    lastActive: "Apr 5, 2025",
  },
  {
    id: "U-1008812",
    cluster: "Cluster C",
    clusterSub: "Feature Seekers",
    score: 0.81,
    band: "High",
    pattern: "Heavy exploration, no conversion",
    cta: "Feature Guidance",
    lastActive: "Apr 2, 2025",
  },
  {
    id: "U-1065542",
    cluster: "Cluster D",
    clusterSub: "Occasional Users",
    score: 0.79,
    band: "High",
    pattern: "Irregular usage, low stickiness",
    cta: "Re-engagement",
    lastActive: "Apr 4, 2025",
  },
];

const ctaLegend = [
  {
    label: "Onboarding Nudge",
    desc: "Encourage early action and engagement",
    dot: "bg-blue-500",
  },
  {
    label: "Setup Assistance",
    desc: "Help users complete setup",
    dot: "bg-emerald-500",
  },
  {
    label: "Feature Guidance",
    desc: "Guide users to key features",
    dot: "bg-amber-500",
  },
  {
    label: "Re-engagement",
    desc: "Bring users back into the product",
    dot: "bg-green-500",
  },
];

// ─────────────────────────────────────────────────────────────────────────────

const UserListPage: React.FC<Props> = () => {
  const [search, setSearch] = useState("");
  const navigate = useNavigate();
  const [pageSize, setPageSize] = useState("10 per page");
  const [riskMin, setRiskMin] = useState(0);
  const [riskMax, setRiskMax] = useState(1);
  const [clusterFilter, setClusterFilter] = useState("All");
  const [ctaFilter, setCtaFilter] = useState("All");
  const [outcomeFilter, setOutcomeFilter] = useState("All");
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [page, setPage] = useState(1);
  // Parse "10 per page" → 10
  const pageSizeNum = parseInt(pageSize, 10) || 10;

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return users.filter((u) => {
      if (q && !u.id.toLowerCase().includes(q)) return false;
      if (u.score < riskMin || u.score > riskMax) return false;
      if (clusterFilter !== "All") {
        const selectedShort = clusterFilter.split(" - ")[0];
        if (u.cluster !== selectedShort) return false;
      }
      if (ctaFilter !== "All" && u.cta !== ctaFilter) return false;
      return true;
    }).sort((a, b) => a.id.localeCompare(b.id));
  }, [search, riskMin, riskMax, clusterFilter, ctaFilter, outcomeFilter]);

  const totalPages = Math.max(1, Math.ceil(filtered.length / pageSizeNum));
  const currentPage = Math.min(page, totalPages); // guard against stale page
  const pagedUsers = filtered.slice(
    (currentPage - 1) * pageSizeNum,
    currentPage * pageSizeNum
  );
  const totalUsers = "2,847";

  const resetFilters = () => {
    setRiskMin(0);
    setRiskMax(1);
    setClusterFilter("All");
    setCtaFilter("All");
    setOutcomeFilter("All");
  };

  const toggleOne = (id: string) => {
    setSelected((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  };

  React.useEffect(() => {
    setPage(1);
  }, [search, riskMin, riskMax, clusterFilter, ctaFilter, outcomeFilter, pageSize]);

  const allVisibleSelected = true

  const toggleAll = () => {
    setSelected((prev) => {
      if (allVisibleSelected) {
        // unselect all currently visible
        const next = new Set(prev);
        filtered.forEach((u) => next.delete(u.id));
        return next;
      }
      // select all currently visible
      const next = new Set(prev);
      filtered.forEach((u) => next.add(u.id));
      return next;
    });
  };

  return (
    <div className="space-y-5">
      {/* ── Breadcrumb ─────────────────────────────────────────────────── */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <nav className="text-xs text-slate-500 flex items-center gap-1.5">
          <span>Drop-Off Analysis</span>
          <ChevronRight size={12} className="text-slate-400" />
          <span>High Risk Users</span>
          <ChevronRight size={12} className="text-slate-400" />
          <span className="text-slate-700">User List</span>
        </nav>
        <div className="flex items-center gap-2 right-0">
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

      {/* ── Main grid: content (left) + side panel (right) ────────────── */}
      <div className="grid grid-cols-1 xl:grid-cols-[1fr_460px] gap-5 items-start">

        {/* ────────────────────────────  LEFT  ──────────────────────────── */}
        <div className="space-y-5">
          {/* "You are viewing" banner */}
          <div className="bg-green-50/40 border border-green-200/60 rounded-xl p-4">
            <div className="flex items-center gap-4 flex-wrap">
              <div className="flex items-center gap-3 flex-1 min-w-[280px]">
                <div className="h-11 w-11 rounded-full bg-green-100 flex items-center justify-center shrink-0">
                  <UsersIcon size={18} className="text-green-600" />
                </div>
                <div>
                  <div className="text-sm font-semibold text-slate-900 flex items-center gap-1.5">
                    You are viewing High Risk Patients (Model v2.3)
                    <button className="text-xs text-blue-600 hover:text-blue-700 font-medium flex items-center gap-1 ml-2">
                      Change <Pencil size={11} />
                    </button>
                  </div>
                  <div className="text-xs text-slate-600 mt-0.5">
                    Top users predicted to drop off in the next 30 days by the
                    LightGBM model.
                  </div>
                </div>
              </div>

              <div className="h-10 w-px bg-green-200 hidden md:block" />

              <div className="flex items-center gap-3 shrink-0">
                <div className="h-11 w-11 rounded-full bg-green-100 flex items-center justify-center">
                  <Target size={18} className="text-green-600" />
                </div>
                <div>
                  <div className="text-[11px] text-slate-500">Entered from</div>
                  <div className="text-sm font-semibold text-slate-900">
                    High Risk Patients (Model)
                  </div>
                </div>
              </div>
            </div>
          </div>

          {/* Headline cards */}
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
            {headlineCards.map((c) => (
              <div
                key={c.label}
                className="bg-white rounded-xl border border-slate-200 p-4"
              >
                <div className="text-[11px] text-slate-500">{c.label}</div>
                <div
                  className={`text-2xl font-bold mt-1 tabular-nums ${c.valueColor}`}
                >
                  {c.value}
                </div>
                <div className="text-[11px] text-slate-500 mt-1">{c.sub}</div>
              </div>
            ))}
          </div>

          {/* Table card */}
          <div className="bg-white rounded-xl border border-slate-200">
            <div className="flex items-center justify-between flex-wrap gap-3 p-4 border-b border-slate-100">
              <div className="flex items-center gap-3">
                <span className="text-xs text-slate-500">
                  Showing {filtered.length === 0 ? 0 : (currentPage - 1) * pageSizeNum + 1}
                  –
                  {Math.min(currentPage * pageSizeNum, filtered.length)} of {totalUsers} users
                </span>
                <PageSizeSelect value={pageSize} onChange={setPageSize} />
              </div>
              <div className="flex items-center gap-2">
                <div className="relative">
                  <Search
                    size={13}
                    className="absolute left-2.5 top-1/2 -translate-y-1/2 text-slate-400"
                  />
                  <input
                    type="text"
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                    placeholder="Search by User ID, email…"
                    className="w-[260px] pl-8 pr-3 py-1.5 rounded-lg border border-slate-200 text-xs placeholder:text-slate-400 focus:outline-none focus:border-green-400 focus:ring-1 focus:ring-green-100"
                  />
                </div>
                {/* <button className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700">
                  <SlidersHorizontal size={13} className="text-slate-500" />
                  Filter
                </button> */}
              </div>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-left text-[11px] text-slate-500 font-medium border-b border-slate-100">
                    <th className="px-4 py-2.5 whitespace-nowrap min-w-[240px]">User ID</th>
                    <th className="px-4 py-2.5">Cluster</th>
                    <th className="px-4 py-2.5 whitespace-nowrap">
                      <div className="inline-flex items-center gap-1">
                        Risk Score{" "}
                        <span className="text-slate-400">(LightGBM)</span>
                        <ChevronDown size={11} />
                      </div>
                    </th>
                    <th className="px-4 py-2.5">Risk Band</th>
                    <th className="px-4 py-2.5">Primary Behaviour Pattern</th>
                    <th className="px-4 py-2.5">CTA Group</th>
                    <th className="px-4 py-2.5">Last Active</th>
                    <th className="px-4 py-2.5">
                      <input
                        type="checkbox"
                        checked={allVisibleSelected}
                        onChange={toggleAll}
                        className="h-3.5 w-3.5 rounded border-slate-300 text-green-600 focus:ring-green-500 cursor-pointer"
                      /> <p className="text-xs inline align-top" >Select All</p>
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {pagedUsers.length === 0 && (
                    <tr>
                      <td
                        colSpan={9}
                        className="px-4 py-8 text-center text-slate-400"
                      >
                        No users match the current filters.
                      </td>
                    </tr>
                  )}
                  {pagedUsers.map((u) => {
                    const cluster = clusterColors[u.cluster] ?? {
                      bg: "bg-slate-50",
                      text: "text-slate-700",
                    };
                    const cta = ctaGroupColors[u.cta] ?? {
                      bg: "bg-slate-50",
                      text: "text-slate-700",
                      dot: "bg-slate-400",
                    };
                    return (
                      <tr
                        key={u.id}
                        className="text-slate-700 hover:bg-slate-50/60"
                      >
                        <td
                          className="px-4 py-2.5 font-medium text-slate-800 tabular-nums cursor-pointer hover:underline"
                          onClick={() => navigate(`/user-details?id=${u.id}`)}
                          title="View user details"
                        >
                          {u.id}
                        </td>
                        <td className="px-4 py-2.5">
                          <div
                            className={`inline-flex flex-col items-start px-2 py-1 rounded-md ${cluster.bg}`}
                          >
                            <span
                              className={`text-[11px] font-semibold ${cluster.text}`}
                            >
                              {u.cluster}
                            </span>
                            <span className="text-[10px] text-slate-500">
                              {u.clusterSub}
                            </span>
                          </div>
                        </td>
                        <td className="px-4 py-2.5 font-semibold text-slate-900 tabular-nums">
                          {u.score.toFixed(2)}
                        </td>
                        <td
                          className={`px-4 py-2.5 font-medium ${riskBandColors[u.band] ?? "text-slate-600"}`}
                        >
                          {u.band}
                        </td>
                        <td className="px-4 py-2.5 text-slate-600">
                          {u.pattern}
                        </td>
                        <td className="px-4 py-2.5">
                          <span
                            className={`inline-flex items-center gap-1.5 px-2 py-0.5 rounded-md text-[11px] font-medium ${cta.bg} ${cta.text}`}
                          >
                            <span
                              className={`h-1.5 w-1.5 rounded-full ${cta.dot}`}
                            />
                            {u.cta}
                          </span>
                        </td>
                        <td className="px-4 py-2.5 text-slate-600 whitespace-nowrap">
                          {u.lastActive}
                        </td>
                        <td className="px-4 py-2.5">
                          <input
                            type="checkbox"
                            checked={selected.has(u.id)}
                            onChange={() => toggleOne(u.id)}
                            className="h-3.5 w-3.5 rounded border-slate-300 text-green-600 focus:ring-green-500 cursor-pointer"
                          />
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
                   {/* Pagination */}
            {(
              <div className="flex items-center justify-center gap-1.5 p-4 border-t border-slate-100">
                <button
                  onClick={() => setPage(Math.max(1, currentPage - 1))}
                  disabled={currentPage === 1}
                  className="h-8 px-2.5 rounded-md text-xs font-medium transition-colors flex items-center gap-1 border border-slate-200 bg-white text-slate-700 hover:bg-slate-50 disabled:opacity-50 disabled:cursor-not-allowed disabled:hover:bg-white"
                >
                  <ChevronRight size={12} className="rotate-180" />
                  Prev
                </button>
                {Array.from({ length: totalPages }, (_, i) => i + 1).map((p) => (
                  <button
                    key={p}
                    onClick={() => setPage(p)}
                    className={`min-w-[32px] h-8 px-2.5 rounded-md text-xs font-medium tabular-nums transition-colors ${
                      p === currentPage
                        ? "bg-green-600 text-white"
                        : "bg-white text-slate-700 border border-slate-200 hover:bg-slate-50"
                    }`}
                  >
                    {p}
                  </button>
                ))}
                <button
                  onClick={() => setPage(Math.min(totalPages, currentPage + 1))}
                  disabled={currentPage === totalPages}
                  className="h-8 px-2.5 rounded-md text-xs font-medium transition-colors flex items-center gap-1 border border-slate-200 bg-white text-slate-700 hover:bg-slate-50 disabled:opacity-50 disabled:cursor-not-allowed disabled:hover:bg-white"
                >
                  Next
                  <ChevronRight size={12} />
                </button>
              </div>
            )}
            </div>
          </div>

          {/* Footer note */}
          <div className="bg-slate-50 border border-slate-200 rounded-xl px-4 py-3 flex items-center justify-between flex-wrap gap-2 text-[11px] text-slate-600">
            <div className="flex items-center gap-2">
              <Info size={12} className="text-slate-400" />
              Risk scores are predicted using the LightGBM model (Drop-Off Risk
              v2.3). Higher scores indicate higher likelihood of dropping off.
            </div>
            <div className="flex items-center gap-4">
              <span>Model: Drop-Off Risk v2.3</span>
              <span>Trained: Apr 28, 2025</span>
              <button className="text-green-600 hover:text-green-700 font-medium flex items-center gap-1">
                View Model Card <ChevronRight size={12} />
              </button>
            </div>
          </div>
        </div>

        {/* ────────────────────────────  RIGHT  ─────────────────────────── */}
        <div className="space-y-4 xl:sticky xl:top-4">
          {/* Why these users */}
          <div className="bg-white rounded-xl border border-slate-200 p-4">
            <h3 className="text-sm font-semibold text-slate-900">
              Why these users?
            </h3>
            <p className="text-xs text-slate-600 mt-2 leading-relaxed">
              These users are selected based on their predicted drop-off risk
              score from the LightGBM model (Drop-Off Risk v2.3).
            </p>
            <p className="text-xs text-slate-600 mt-2 leading-relaxed">
              They are ranked by risk score (highest first) to help prioritise
              intervention.
            </p>
            <button className="mt-3 text-xs font-medium text-green-600 hover:text-green-700 flex items-center gap-1">
              Learn more about the model <ChevronRight size={12} />
            </button>
          </div>

          {/* Filters */}
          <div className="bg-white rounded-xl border border-slate-200 p-4">
            <div className="flex items-center justify-between mb-3">
              <h3 className="text-sm font-semibold text-slate-900">Filters</h3>
              <button
                onClick={resetFilters}
                className="text-xs text-green-600 hover:text-green-700 font-medium"
              >
                Reset all
              </button>
            </div>

            <div className="space-y-4">
              <div>
                <div className="text-xs font-medium text-slate-700 mb-1.5">
                  Risk Score (LightGBM)
                </div>
                <DualRange
                  min={riskMin}
                  max={riskMax}
                  onChange={(lo, hi) => {
                    setRiskMin(lo);
                    setRiskMax(hi);
                  }}
                />
                <div className="flex items-center justify-between text-[11px] text-slate-500 mt-1.5 tabular-nums">
                  <span>0.0</span>
                  <span>
                    {riskMin.toFixed(1)} – {riskMax.toFixed(1)}
                  </span>
                  <span>1.0</span>
                </div>
              </div>

              <FilterSelect
                label="Cluster"
                value={clusterFilter}
                options={[
                  "All",
                  "Cluster A - Early Inaction",
                  "Cluster B - Setup Starters",
                  "Cluster C - Feature Seekers",
                  "Cluster D - Occasional Users",
                  "Cluster E - Support Seekers",
                  "Cluster F - Price Sensitive",
                ]}
                onChange={setClusterFilter}
              />
              <FilterSelect
                label="CTA Group"
                value={ctaFilter}
                options={[
                  "All",
                  "Onboarding Nudge",
                  "Setup Assistance",
                  "Feature Guidance",
                  "Re-engagement",
                ]}
                onChange={setCtaFilter}
              />
              <FilterSelect
                label="Actual Outcome"
                value={outcomeFilter}
                options={["All", "Dropped Off", "At Risk"]}
                onChange={setOutcomeFilter}
              />

              {/* <button className="w-full px-3 py-2 rounded-lg bg-green-600 hover:bg-green-700 text-white text-xs font-semibold">
                Apply Filters
              </button> */}
            </div>
          </div>

          {/* CTA Group Legend */}
          <div className="bg-white rounded-xl border border-slate-200 p-4">
            <h3 className="text-sm font-semibold text-slate-900 mb-3">
              CTA Group Legend
            </h3>
            <div className="space-y-2.5">
              {ctaLegend.map((c) => (
                <div key={c.label} className="flex items-start gap-2">
                  <span
                    className={`h-2 w-2 rounded-full ${c.dot} mt-1.5 shrink-0`}
                  />
                  <div>
                    <div className="text-xs font-medium text-slate-800">
                      {c.label}
                    </div>
                    <div className="text-[11px] text-slate-500">{c.desc}</div>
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

// ─────────────────────────────────────────────────────────────────────────────
// Sub-components
// ─────────────────────────────────────────────────────────────────────────────

const PageSizeSelect: React.FC<{
  value: string;
  onChange: (v: string) => void;
}> = ({ value, onChange }) => (
  <div className="relative">
    <select
      value={value}
      onChange={(e) => onChange(e.target.value)}
      className="appearance-none pr-7 pl-3 py-1.5 rounded-lg border border-slate-200 text-xs text-slate-700 bg-white hover:bg-slate-50 focus:outline-none cursor-pointer"
    >
      <option>10 per page</option>
      <option>25 per page</option>
      <option>50 per page</option>
      <option>100 per page</option>
    </select>
    <ChevronDown
      size={11}
      className="absolute right-2 top-1/2 -translate-y-1/2 text-slate-400 pointer-events-none"
    />
  </div>
);

const FilterSelect: React.FC<{
  label: string;
  value: string;
  options: string[];
  onChange: (v: string) => void;
}> = ({ label, value, options, onChange }) => (
  <div>
    <div className="text-xs font-medium text-slate-700 mb-1.5">{label}</div>
    <div className="relative">
      <select
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className="w-full appearance-none pr-8 pl-3 py-2 rounded-lg border border-slate-200 text-xs text-slate-700 bg-white hover:bg-slate-50 focus:outline-none cursor-pointer"
      >
        {options.map((o) => (
          <option key={o} value={o}>
            {o}
          </option>
        ))}
      </select>
      <ChevronDown
        size={12}
        className="absolute right-2.5 top-1/2 -translate-y-1/2 text-slate-400 pointer-events-none"
      />
    </div>
  </div>
);

const DualRange: React.FC<{
  min: number;
  max: number;
  onChange: (lo: number, hi: number) => void;
}> = ({ min, max, onChange }) => {
  // Single visual track + two stacked range inputs (Tailwind-only).
  return (
    <div className="relative h-6">
      <div className="absolute top-1/2 -translate-y-1/2 left-0 right-0 h-1 bg-slate-100 rounded-full" />
      <div
        className="absolute top-1/2 -translate-y-1/2 h-1 bg-green-500 rounded-full"
        style={{ left: `${min * 100}%`, right: `${(1 - max) * 100}%` }}
      />
      <input
        type="range"
        min={0}
        max={1}
        step={0.01}
        value={min}
        onChange={(e) => {
          const v = Number(e.target.value);
          if (v <= max) onChange(v, max);
        }}
        className="absolute inset-0 w-full appearance-none bg-transparent pointer-events-none [&::-webkit-slider-thumb]:pointer-events-auto [&::-webkit-slider-thumb]:appearance-none [&::-webkit-slider-thumb]:h-4 [&::-webkit-slider-thumb]:w-4 [&::-webkit-slider-thumb]:rounded-full [&::-webkit-slider-thumb]:bg-white [&::-webkit-slider-thumb]:border-2 [&::-webkit-slider-thumb]:border-green-500 [&::-webkit-slider-thumb]:cursor-pointer"
      />
      <input
        type="range"
        min={0}
        max={1}
        step={0.01}
        value={max}
        onChange={(e) => {
          const v = Number(e.target.value);
          if (v >= min) onChange(min, v);
        }}
        className="absolute inset-0 w-full appearance-none bg-transparent pointer-events-none [&::-webkit-slider-thumb]:pointer-events-auto [&::-webkit-slider-thumb]:appearance-none [&::-webkit-slider-thumb]:h-4 [&::-webkit-slider-thumb]:w-4 [&::-webkit-slider-thumb]:rounded-full [&::-webkit-slider-thumb]:bg-white [&::-webkit-slider-thumb]:border-2 [&::-webkit-slider-thumb]:border-green-500 [&::-webkit-slider-thumb]:cursor-pointer"
      />
    </div>
  );
};

export default UserListPage;
