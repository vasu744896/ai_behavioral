import React, { useState } from "react";
import { Search, Filter, Download } from "lucide-react";

// ─────────────────────────────────────────────────────────────────────────────
// SIZE TOKENS — Change these to scale the whole page consistently.
// Use any Tailwind text-* class or arbitrary [px] value.
// ─────────────────────────────────────────────────────────────────────────────

const SIZES = {
  // Filter bar
  searchInput: "text-sm",        // search input text
  filterLabel: "text-sm",        // filter dropdown text
  filterButton: "text-sm",       // "More Filters" button

  // Table
  tableHeader: "text-sm",        // column header labels ("Patient ID", "Age", etc.)
  tableCell: "text-sm",          // body cell text
  tableMeta: "text-sm",          // "Showing 1 – 10 of 12,450 patients"

  // Badges (pills)
  badgeText: "text-xs",          // "High", "Active", "Inactive"

  // Icons (numeric for lucide)
  iconSm: 14,
  iconMd: 16,
};

// ─────────────────────────────────────────────────────────────────────────────
// Data types & data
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
  </div>
);

interface Patient {
  id: string;
  age: string;
  type: string;
  lastA1c: string;
  trend: number[]; // mini sparkline
  riskLevel: "High" | "Medium" | "Low";
  activity: "Active" | "Inactive";
  lastLogin: string;
}
const patients: Patient[] = [
  { id: "U-1234567", age: "58/M", type: "Type 2", lastA1c: "8.2%", trend: [8.0, 7.9, 8.1, 8.3, 8.5, 8.4, 8.2], riskLevel: "High", activity: "Active", lastLogin: "May 14, 2024" },
  { id: "U-2345678", age: "42/F", type: "Type 1", lastA1c: "7.1%", trend: [7.5, 7.4, 7.3, 7.2, 7.1, 7.0, 7.1], riskLevel: "Medium", activity: "Active", lastLogin: "May 13, 2024" },
  { id: "U-3456789", age: "65/M", type: "Type 2", lastA1c: "9.4%", trend: [8.9, 9.0, 9.1, 9.2, 9.3, 9.4, 9.4], riskLevel: "High", activity: "Inactive", lastLogin: "Apr 28, 2024" },
  { id: "U-4567890", age: "51/M", type: "Type 2", lastA1c: "6.8%", trend: [7.2, 7.1, 7.0, 6.9, 6.8, 6.8, 6.8], riskLevel: "Low", activity: "Active", lastLogin: "May 14, 2024" },
  { id: "U-5678901", age: "38/F", type: "Type 1", lastA1c: "7.5%", trend: [7.8, 7.7, 7.6, 7.5, 7.6, 7.5, 7.5], riskLevel: "Medium", activity: "Active", lastLogin: "May 12, 2024" },
  { id: "U-6789012", age: "72/M", type: "Type 2", lastA1c: "10.1%", trend: [9.5, 9.7, 9.8, 10.0, 10.1, 10.1, 10.1], riskLevel: "High", activity: "Inactive", lastLogin: "Apr 14, 2024" },
  { id: "U-7890123", age: "45/F", type: "Type 2", lastA1c: "7.8%", trend: [8.2, 8.1, 8.0, 7.9, 7.8, 7.8, 7.8], riskLevel: "Medium", activity: "Active", lastLogin: "May 14, 2024" },
  { id: "U-8901234", age: "29/M", type: "Type 1", lastA1c: "6.5%", trend: [6.8, 6.7, 6.6, 6.5, 6.5, 6.5, 6.5], riskLevel: "Low", activity: "Active", lastLogin: "May 14, 2024" },
  { id: "U-9012345", age: "60/M", type: "Type 2", lastA1c: "8.9%", trend: [8.5, 8.6, 8.7, 8.8, 8.9, 8.9, 8.9], riskLevel: "High", activity: "Inactive", lastLogin: "Apr 18, 2024" },
  { id: "U-0123456", age: "47/M", type: "Type 2", lastA1c: "7.3%", trend: [7.6, 7.5, 7.4, 7.3, 7.3, 7.3, 7.3], riskLevel: "Medium", activity: "Active", lastLogin: "May 11, 2024" },
];

const riskColors: Record<Patient["riskLevel"], string> = {
  High: "bg-rose-50 text-rose-600",
  Medium: "bg-amber-50 text-amber-700",
  Low: "bg-emerald-50 text-emerald-700",
};

const activityColors: Record<Patient["activity"], string> = {
  Active: "bg-emerald-50 text-emerald-700",
  Inactive: "bg-slate-100 text-slate-600",
};

// ─────────────────────────────────────────────────────────────────────────────
// PATIENT LIST PAGE
// ─────────────────────────────────────────────────────────────────────────────

const PatientListPage: React.FC = () => {
  const [search, setSearch] = useState("");

  const [page, setPage] = useState(1);
  const [pageSize, setPageSize] = useState("10 per page");
  const pageSizeNum = parseInt(pageSize, 10) || 10;

  const totalPages = 1

  React.useEffect(() => {
    setPage(1);
  }, [pageSize]);

  const pagedPatients = patients.slice(
    (page - 1) * pageSizeNum,
    page * pageSizeNum
  );

  return (
    <div className="bg-slate-50 min-h-screen p-6">
      {/* Filter bar */}
      <div className="bg-white rounded-xl border border-slate-200 p-4 mb-5">
        <div className="flex items-center gap-3 flex-wrap">
          <div className="relative flex-1 min-w-[240px]">
            <Search
              size={SIZES.iconSm}
              className="absolute left-3 top-1/2 -translate-y-1/2 text-slate-400"
            />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search by Patient ID"
              className={`w-full pl-9 pr-3 py-2 rounded-lg border border-slate-200 ${SIZES.searchInput} placeholder:text-slate-400 focus:outline-none focus:border-blue-400`}
            />
          </div>
          <FilterSelect label="Diabetes Type" options={["All", "Type 1", "Type 2"]} />
          <FilterSelect label="A1c Control" options={["All", "Controlled (<7%)", "Uncontrolled (≥7%)"]} />
          <FilterSelect label="Risk Level" options={["All", "High", "Medium", "Low"]} />
          <FilterSelect label="Activity" options={["All", "Active", "Inactive"]} />
          <button
            className={`flex items-center gap-1.5 px-3 py-2 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 ${SIZES.filterButton} font-medium text-slate-700`}
          >
            <Filter size={SIZES.iconSm} className="text-slate-500" />
            More Filters
          </button>
        </div>
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl border border-slate-200">
        <div className="flex items-center justify-between flex-wrap gap-3 p-4 border-b border-slate-100">
          <div className="flex items-center gap-3">
            <span className={`${SIZES.tableMeta} text-slate-500`}>
              Showing {patients.length === 0 ? 0 : (page - 1) * pageSizeNum + 1}
              –
              {Math.min(page * pageSizeNum, patients.length)}
              {" "}of 56,842 patients
            </span>

            <PageSizeSelect
              value={pageSize}
              onChange={setPageSize}
            />
          </div>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className={`text-left ${SIZES.tableHeader} text-slate-500 font-medium border-b border-slate-100`}>
                <th className="px-4 py-3">User ID</th>
                <th className="px-4 py-3">Age/Sex</th>
                <th className="px-4 py-3">Type</th>
                <th className="px-4 py-3">Last A1c</th>
                <th className="px-4 py-3">A1c Trend (12 mo) </th>
                <th className="px-4 py-3">Risk Level</th>
                <th className="px-4 py-3">Malafi Activity</th>
                <th className="px-4 py-3">Last Malafi Login</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {pagedPatients.map((p) => (
                <tr key={p.id} className={`${SIZES.tableCell} text-slate-700 hover:bg-slate-50/60`}>
                  <td className="px-4 py-3 font-semibold text-green-600 tabular-nums">
                    {p.id}
                  </td>
                  <td className="px-4 py-3 tabular-nums">{p.age}</td>
                  <td className="px-4 py-3">{p.type}</td>
                  <td className="px-4 py-3 font-semibold text-slate-900 tabular-nums">
                    {p.lastA1c}
                  </td>
                  <td className="px-4 py-3">
                    <Sparkline data={p.trend} />
                  </td>
                  <td className="px-4 py-3">
                    <span
                      className={`inline-flex items-center px-2 py-0.5 rounded ${SIZES.badgeText} font-semibold ${riskColors[p.riskLevel]}`}
                    >
                      {p.riskLevel}
                    </span>
                  </td>
                  <td className="px-4 py-3">
                    <span
                      className={`inline-flex items-center px-2 py-0.5 rounded ${SIZES.badgeText} font-semibold ${activityColors[p.activity]}`}
                    >
                      {p.activity}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-slate-600 whitespace-nowrap">
                    {p.lastLogin}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          { (
            <div className="flex items-center justify-center gap-1.5 p-4 border-t border-slate-100">
              <button
                onClick={() => setPage(Math.max(1, page - 1))}
                disabled={page === 1}
                className="h-8 px-2.5 rounded-md text-xs font-medium transition-colors flex items-center gap-1 border border-slate-200 bg-white text-slate-700 hover:bg-slate-50 disabled:opacity-50 disabled:cursor-not-allowed disabled:hover:bg-white"
              >
                ← Prev
              </button>
              {Array.from({ length: totalPages }, (_, i) => i + 1).map((p) => (
                <button
                  key={p}
                  onClick={() => setPage(p)}
                  className={`min-w-[32px] h-8 px-2.5 rounded-md text-xs font-medium ${p === page
                    ? "bg-green-600 text-white"
                    : "bg-white text-slate-700 border border-slate-200 hover:bg-slate-50"
                    }`}
                >
                  {p}
                </button>
              ))}
              <button
                onClick={() => setPage(Math.min(totalPages, page + 1))}
                disabled={page === totalPages}
                className="h-8 px-2.5 rounded-md text-xs font-medium transition-colors flex items-center gap-1 border border-slate-200 bg-white text-slate-700 hover:bg-slate-50 disabled:opacity-50 disabled:cursor-not-allowed disabled:hover:bg-white"
              >
                Next →
              </button>
            </div>
          )}
        </div>
      </div>
    </div>
  );
};

// ─── Sub-components ────────────────────────────────────────────────────────

const FilterSelect: React.FC<{ label: string; options: string[] }> = ({
  label,
  options,
}) => (
  <div className="relative">
    <select
      className={`appearance-none pr-8 pl-3 py-2 rounded-lg border border-slate-200 ${SIZES.filterLabel} text-slate-700 bg-white hover:bg-slate-50 focus:outline-none cursor-pointer`}
    >
      <option>{label}: All</option>
      {options.slice(1).map((o) => (
        <option key={o}>{`${label}: ${o}`}</option>
      ))}
    </select>
    <svg
      className="absolute right-2.5 top-1/2 -translate-y-1/2 w-3.5 h-3.5 text-slate-400 pointer-events-none"
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
    >
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 9l-7 7-7-7" />
    </svg>
  </div>
);

const Sparkline: React.FC<{ data: number[] }> = ({ data }) => {
  const W = 80;
  const H = 24;
  const min = Math.min(...data);
  const max = Math.max(...data);
  const range = max - min || 1;

  const points = data
    .map((v, i) => {
      const x = (i / (data.length - 1)) * W;
      const y = H - ((v - min) / range) * H;
      return `${x},${y}`;
    })
    .join(" ");

  const trending = data[data.length - 1] > data[0];

  return (
    <svg viewBox={`0 0 ${W} ${H}`} className="w-20 h-6">
      <polyline
        fill="none"
        stroke={trending ? "#ef4444" : "#22c55e"}
        strokeWidth="1.5"
        points={points}
      />
    </svg>
  );
};

export default PatientListPage;