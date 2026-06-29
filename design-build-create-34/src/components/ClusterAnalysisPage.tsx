import React from "react";
import {
  ArrowLeft,
  Share2,
  Download,
  Users,
  Info,
  Zap,
  GitBranch,
  Megaphone,
  BarChart3,
  Target,
  Sparkles,
  ChevronRight,
  ArrowRight,
} from "lucide-react";
import { useNavigate } from "react-router-dom";

interface Props {
  dateRange?: { from: Date; to: Date };
}

// ─── Mock data (unchanged) ───────────────────────────────────────────────────
const ageData = [
  { age: "18-24", pct: 38.7 },
  { age: "25-34", pct: 34.2 },
  { age: "35-44", pct: 16.6 },
  { age: "45-54", pct: 7.6 },
  { age: "55+",   pct: 2.9 },
];

const channelData = [
  { name: "Mobile App",  pct: 62.3 },
  { name: "Web",         pct: 23.6 },
  { name: "iOS App",     pct: 9.4 },
  { name: "Android App", pct: 4.7 },
];

const clusterMetrics = [
  { label: "Drop-off Rate",     val: "84.1%", sub: "vs 72.1% overall" },
  { label: "Returned Later",    val: "18.2%", sub: "vs 21.6% overall" },
  { label: "Completed Later",   val: "7.9%",  sub: "vs 11.3% overall" },
  { label: "Avg. Sessions",     val: "1.9",   sub: "vs 3.6 overall" },
];

const outcomes = [
  { c: "bg-emerald-500", l: "Returned & Completed Later", v: "18.2%", vs: "vs 21.6%" },
  { c: "bg-blue-500",    l: "Switched Channel",            v: "27.6%", vs: "vs 22.4%" },
  { c: "bg-slate-300",   l: "No Further Activity",         v: "54.2%", vs: "vs 56.0%" },
];

const sessionFlow = [
  { n: 1, t: "Session 1", s: "App Open",          pct: 100, vs: null },
  { n: 2, t: "Session 2", s: "Browse / Explore",  pct: 41,  vs: "-59%" },
  { n: 3, t: "Session 3", s: "No Key Action",     pct: 14,  vs: "-66%" },
];

const drivers = [
  { rank: 1, name: "No key action in first 3 sessions", pct: 52.3 },
  { rank: 2, name: "Low feature adoption",              pct: 20.1 },
  { rank: 3, name: "Drop-off at payment step",          pct: 12.8 },
  { rank: 4, name: "Too many steps / friction",         pct: 8.7 },
  { rank: 5, name: "Confusing navigation",              pct: 6.1 },
];

const interventions = [
  { icon: Zap,       iconColor: "text-blue-600",    iconBg: "bg-blue-50",    title: "Trigger in-app nudges in first session", desc: "Guide users to complete first key action.",   impact: "High Impact",   impactColor: "bg-emerald-50 text-emerald-700 border-emerald-200" },
  { icon: GitBranch, iconColor: "text-emerald-600", iconBg: "bg-emerald-50", title: "Simplify early journey",                  desc: "Reduce steps and surface key actions earlier.", impact: "High Impact",   impactColor: "bg-emerald-50 text-emerald-700 border-emerald-200" },
  { icon: Megaphone, iconColor: "text-amber-600",   iconBg: "bg-amber-50",   title: "Onboarding walkthrough",                  desc: "Show value quickly in first session.",         impact: "Medium Impact", impactColor: "bg-amber-50 text-amber-700 border-amber-200" },
  { icon: Sparkles,  iconColor: "text-orange-600",  iconBg: "bg-orange-50",  title: "Personalised content / offers",           desc: "Increase relevance early in the journey.",     impact: "Medium Impact", impactColor: "bg-amber-50 text-amber-700 border-amber-200" },
];

const nextSteps = [
  { icon: Users,     title: "View Users in This Cluster", desc: "See the full list of users in Cluster A." },
  { icon: GitBranch, title: "View User Journeys",         desc: "Explore common drop-off paths." },
  { icon: Megaphone, title: "Design Interventions",       desc: "Create and test targeted interventions." },
  { icon: BarChart3, title: "View Model Insights",        desc: "See risk and driver insights for this cluster." },
];

const sampleUsers = [
  { id: "User_10293", initials: "JS", color: "bg-blue-500",   score: 0.92, last: "Apr 27, 2025", driver: "No key action in first 3 sessions", sessions: 1, drop: "Session 1 (App Open)" },
  { id: "User_77102", initials: "MR", color: "bg-rose-500",   score: 0.87, last: "Apr 27, 2025", driver: "No key action in first 3 sessions", sessions: 2, drop: "Session 2 (Browse)" },
  { id: "User_88421", initials: "AK", color: "bg-amber-500",  score: 0.89, last: "Apr 26, 2025", driver: "Low feature adoption",              sessions: 3, drop: "Session 2 (Browse)" },
  { id: "User_55218", initials: "DP", color: "bg-green-500", score: 0.82, last: "Apr 25, 2025", driver: "Drop-off at payment step",          sessions: 2, drop: "Session 2 (Payment)" },
  { id: "User_42177", initials: "SM", color: "bg-slate-500",  score: 0.80, last: "Apr 25, 2025", driver: "No key action in first 3 sessions", sessions: 1, drop: "Session 1 (App Open)" },
];

// ─────────────────────────────────────────────────────────────────────────────

const ClusterAnalysisPage: React.FC<Props> = () => {
  const navigate = useNavigate();

  return (
    <div className="space-y-5 -mt-2">
      {/* ── Header ─────────────────────────────────────────────────────── */}
      <div>
        <span className="flex items-center gap-1.5 text-xs text-slate-500 hover:text-slate-700 mb-3 italic">
          Note: Cluster analysis is based on affected / at-risk patients only.
        </span>
        <div className="flex items-start justify-between flex-wrap gap-3">
          <div>
            <div className="flex items-center gap-3 flex-wrap">
              <span className="text-base text-slate-700 font-medium">
                Cluster A – Early Inaction Users
              </span>
              <span className="bg-green-100 text-green-700 text-[11px] font-medium px-2 py-1 rounded-md">
                Drop-off Segment
              </span>
            </div>
            <p className="text-sm text-slate-500 mt-1">
              Users who take no key action in their first 3 sessions. Least likely to return or complete later.
            </p>
          </div>
          <div className="flex items-center gap-2">
            <button className="flex items-center gap-1.5 text-xs font-medium text-slate-700 bg-white border border-slate-200 hover:bg-slate-50 rounded-lg px-3 py-2" onClick={() => navigate("/dropoff")}>
              <ArrowLeft size={14} />  Back to Population Analysis
            </button>
            <button className="flex items-center gap-1.5 text-xs font-medium text-slate-700 bg-white border border-slate-200 hover:bg-slate-50 rounded-lg px-3 py-2">
              <Share2 size={14} /> Share
            </button>
            <button className="flex items-center gap-1.5 text-xs font-medium text-slate-700 bg-white border border-slate-200 hover:bg-slate-50 rounded-lg px-3 py-2">
              <Download size={14} /> Export
            </button>
            <button className="flex items-center gap-1.5 text-xs font-medium text-white bg-slate-900 hover:bg-slate-800 rounded-lg px-3 py-2">
              View Users in This Cluster <ArrowRight size={12} />
            </button>
          </div>
        </div>
      </div>

      {/* ── Top row: Cluster stats | Outcome Summary | Key Takeaway ─── */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-4">
        {/* Cluster size + 4 metrics */}
        <div className="lg:col-span-6 bg-white rounded-xl border border-slate-200 p-5 shadow-sm">
          <div className="flex items-start gap-5 flex-wrap">
            <div className="flex items-center gap-3 shrink-0">
              <div className="h-14 w-14 rounded-full bg-green-100 flex items-center justify-center">
                <Users size={22} className="text-green-600" />
              </div>
              <div>
                <div className="text-xs text-slate-500">Cluster Size</div>
                <div className="text-2xl font-bold text-slate-900">3,786</div>
                <div className="text-base font-semibold text-slate-700">42.3%</div>
                <div className="text-[11px] text-slate-500">of affected users</div>
              </div>
            </div>
            <div className="flex-1 grid grid-cols-2 sm:grid-cols-4 gap-4">
              {clusterMetrics.map((s) => (
                <div key={s.label}>
                  <div className="text-[11px] text-slate-500">{s.label}</div>
                  <div className="text-xl font-bold text-slate-900 mt-1">{s.val}</div>
                  <div className="text-[11px] text-slate-500 mt-1">{s.sub}</div>
                </div>
              ))}
            </div>
          </div>
        </div>

        {/* Outcome Summary */}
        <div className="lg:col-span-4 bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <div className="text-xs font-semibold text-slate-700 mb-3">
            Outcome Summary{" "}
            <span className="text-slate-400 font-normal">(vs All Affected Users)</span>
          </div>
          <div className="space-y-2.5">
            {outcomes.map((o) => (
              <div key={o.l} className="flex items-center justify-between text-xs">
                <div className="flex items-center gap-2">
                  <span className={`h-2 w-2 rounded-full ${o.c}`}></span>
                  <span className="text-slate-700">{o.l}</span>
                </div>
                <div className="flex items-center gap-2">
                  <span className="font-semibold text-slate-900">{o.v}</span>
                  <span className="text-slate-400 text-[11px]">{o.vs}</span>
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Key Takeaway */}
        <div className="lg:col-span-2 bg-green-50 border border-green-200 rounded-xl p-4">
          <div className="text-sm font-semibold text-green-900 mb-2">Key Takeaway</div>
          <p className="text-xs text-green-800 leading-relaxed">
            Cluster A users are the least likely to return or complete later. Early engagement interventions are critical.
          </p>
        </div>
      </div>

      {/* ── Profile + First 3 Sessions ───────────────────────────────── */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        {/* Who are they? */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <h3 className="text-sm font-semibold text-slate-900 mb-3">
            Who are they? (Profile Overview)
          </h3>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
            {/* Age Distribution */}
            <div>
              <div className="text-xs font-medium text-slate-700 mb-2">Age Distribution</div>
              <div className="space-y-1.5">
                {ageData.map((a) => (
                  <div key={a.age} className="grid grid-cols-12 items-center gap-1">
                    <span className="col-span-3 text-[11px] text-slate-600">{a.age}</span>
                    <div className="col-span-7 h-2.5 bg-slate-100 rounded-sm overflow-hidden">
                      <div className="h-full bg-green-500" style={{ width: `${a.pct}%` }} />
                    </div>
                    <span className="col-span-2 text-right text-[11px] text-slate-700 font-medium">
                      {a.pct}%
                    </span>
                  </div>
                ))}
              </div>
            </div>

            {/* Device donut */}
            <div>
              <div className="text-xs font-medium text-slate-700 mb-2">Device</div>
              <div className="flex items-center gap-3">
                <svg viewBox="0 0 36 36" className="w-20 h-20">
                  <circle cx="18" cy="18" r="15.9" fill="none" stroke="#e2e8f0" strokeWidth="4" />
                  <circle cx="18" cy="18" r="15.9" fill="none" stroke="#10b981" strokeWidth="4"
                    strokeDasharray="78 100" transform="rotate(-90 18 18)" />
                  <circle cx="18" cy="18" r="15.9" fill="none" stroke="red" strokeWidth="4"
                    strokeDasharray="17 100" strokeDashoffset="-78" transform="rotate(-90 18 18)" />
                  <circle cx="18" cy="18" r="15.9" fill="none" stroke="#f59e0b" strokeWidth="4"
                    strokeDasharray="5 100" strokeDashoffset="-95" transform="rotate(-90 18 18)" />
                </svg>
                <div className="space-y-1 text-[11px]">
                  <div className="flex items-center gap-1.5">
                    <span className="h-2 w-2 rounded-full bg-green-600" />
                    <span className="text-slate-700">Mobile</span>
                    <span className="text-slate-500">78.1%</span>
                  </div>
                  <div className="flex items-center gap-1.5">
                    <span className="h-2 w-2 rounded-full bg-red-500" />
                    <span className="text-slate-700">Desktop</span>
                    <span className="text-slate-500">17.4%</span>
                  </div>
                  <div className="flex items-center gap-1.5">
                    <span className="h-2 w-2 rounded-full bg-amber-500" />
                    <span className="text-slate-700">Tablet</span>
                    <span className="text-slate-500">4.5%</span>
                  </div>
                </div>
              </div>
            </div>

            {/* Top Channels */}
            <div>
              <div className="text-xs font-medium text-slate-700 mb-2">Top Channels</div>
              <div className="space-y-1.5">
                {channelData.map((c) => (
                  <div key={c.name} className="grid grid-cols-12 items-center gap-1">
                    <span className="col-span-5 text-[11px] text-slate-600">{c.name}</span>
                    <div className="col-span-5 h-2.5 bg-slate-100 rounded-sm overflow-hidden">
                      <div className="h-full bg-green-500" style={{ width: `${c.pct}%` }} />
                    </div>
                    <span className="col-span-2 text-right text-[11px] text-slate-700 font-medium">
                      {c.pct}%
                    </span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>

        {/* What happens in the first 3 sessions */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <h3 className="text-sm font-semibold text-slate-900">
            What happens in the first 3 sessions?
          </h3>
          <p className="text-xs text-slate-500 mt-1">Common behaviour pattern before drop-off</p>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4 mt-4 items-end">
            {sessionFlow.map((s, i, arr) => (
              <div key={s.n} className="relative">
                <div className="flex items-center gap-2 mb-2">
                  <div className="h-6 w-6 rounded-full bg-slate-100 text-slate-700 text-xs font-semibold flex items-center justify-center">
                    {s.n}
                  </div>
                  <div>
                    <div className="text-xs font-semibold text-slate-900">{s.t}</div>
                    <div className="text-[11px] text-slate-500">{s.s}</div>
                  </div>
                  {i < arr.length - 1 && (
                    <ArrowRight size={14} className="text-slate-300 ml-auto hidden md:block" />
                  )}
                </div>
                <div className="flex items-center gap-2">
                  <div className="flex-1 h-3 bg-green-100 rounded-sm overflow-hidden">
                    <div className="h-full bg-green-500" style={{ width: `${s.pct}%` }} />
                  </div>
                  <span className="text-xs font-semibold text-slate-700">{s.pct}%</span>
                </div>
                {s.vs && <div className="text-[11px] text-rose-600 mt-1">{s.vs}</div>}
              </div>
            ))}
          </div>
          <div className="mt-4 flex items-center gap-2 text-[11px] text-slate-500 bg-slate-50 rounded-lg p-2">
            <Info size={12} />
            Majority drop-off before taking any key action.
          </div>
        </div>
      </div>

      {/* ── Drivers + Interventions + Next Steps (Next Steps in green) ─ */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        {/* Drivers */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <h3 className="text-sm font-semibold text-slate-900">
            Why do they drop off? (Top Behavioural Drivers)
          </h3>
          <p className="text-[11px] text-slate-500 mt-0.5">Based on drop-off patterns within this cluster</p>
          <div className="space-y-2 mt-3">
            {drivers.map((d) => (
              <div key={d.rank} className="grid grid-cols-12 items-center gap-2">
                <div className="col-span-1 flex items-center gap-1.5">
                  <Target size={12} className="text-slate-400" />
                  <span className="text-[11px] text-slate-500">{d.rank}</span>
                </div>
                <span className="col-span-6 text-xs text-slate-700">{d.name}</span>
                <div className="col-span-3 h-2.5 bg-slate-100 rounded-sm overflow-hidden">
                  <div className="h-full bg-green-500" style={{ width: `${d.pct}%` }} />
                </div>
                <span className="col-span-2 text-right text-xs text-slate-700 font-medium">
                  {d.pct}%
                </span>
              </div>
            ))}
          </div>
          <button className="mt-3 text-xs text-green-600 hover:text-green-700 font-medium flex items-center gap-1">
            View all drivers <ArrowRight size={12} />
          </button>
        </div>

        {/* Interventions */}
        <div className="bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <h3 className="text-sm font-semibold text-slate-900">
            What actions can help? (Intervention Ideas)
          </h3>
          <p className="text-[11px] text-slate-500 mt-0.5">Recommended actions for this cluster</p>
          <div className="space-y-3 mt-3">
            {interventions.map((iv) => {
              const Icon = iv.icon;
              return (
                <div key={iv.title} className="flex items-start justify-between gap-2">
                  <div className="flex items-start gap-2 flex-1 min-w-0">
                    <div className={`h-8 w-8 rounded-lg ${iv.iconBg} flex items-center justify-center shrink-0`}>
                      <Icon size={14} className={iv.iconColor} />
                    </div>
                    <div className="min-w-0">
                      <div className="text-xs font-semibold text-slate-900 truncate">{iv.title}</div>
                      <div className="text-[11px] text-slate-500 truncate">{iv.desc}</div>
                    </div>
                  </div>
                  <span className={`text-[10px] font-medium px-2 py-1 rounded-md border whitespace-nowrap ${iv.impactColor}`}>
                    {iv.impact}
                  </span>
                </div>
              );
            })}
          </div>
        </div>

        {/* Next Steps — green background */}
        <div className="bg-green-50 border border-green-200 rounded-xl p-4">
          <h3 className="text-sm font-semibold text-green-900 mb-3">Next Steps</h3>
          <div className="space-y-2">
            {nextSteps.map((n) => {
              const Icon = n.icon;
              return (
                <button
                  key={n.title}
                  className="w-full flex items-center gap-2.5 p-2.5 rounded-lg hover:bg-white/60 text-left border border-transparent hover:border-green-200 transition-colors"
                >
                  <div className="h-8 w-8 rounded-lg bg-white flex items-center justify-center shrink-0">
                    <Icon size={14} className="text-green-600" />
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="text-xs font-semibold text-green-900">{n.title}</div>
                    <div className="text-[11px] text-green-700/70 truncate">{n.desc}</div>
                  </div>
                  <ChevronRight size={14} className="text-green-400" />
                </button>
              );
            })}
          </div>
        </div>
      </div>

      {/* ── Representative Users + How was this created ──────────────── */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4 items-start">
        <div className="lg:col-span-2 bg-white rounded-xl border border-slate-200 p-4 shadow-sm">
          <div className="flex items-center gap-1.5">
            <h3 className="text-sm font-semibold text-slate-900">
              Representative Users (Sample from this Cluster)
            </h3>
            <Info size={12} className="text-slate-400" />
          </div>
          <p className="text-[11px] text-slate-500 mt-0.5">
            Sample of users in Cluster A showing highest risk
          </p>
          <div className="overflow-x-auto mt-3">
            <table className="w-full text-xs">
              <thead>
                <tr className="text-left text-[11px] text-slate-500 font-medium">
                  <th className="pb-2 pr-3">User ID</th>
                  <th className="pb-2 pr-3">Risk Score (LightGBM)</th>
                  <th className="pb-2 pr-3">Last Active</th>
                  <th className="pb-2 pr-3">Primary Driver</th>
                  <th className="pb-2 pr-3 text-center">Sessions</th>
                  <th className="pb-2 pr-3">First Drop-off Point</th>
                  <th className="pb-2"></th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {sampleUsers.map((u) => (
                  <tr key={u.id} className="text-slate-700">
                    <td className="py-2.5 pr-3">
                      <div className="flex items-center gap-2">
                        <span className={`h-6 w-6 rounded-full ${u.color} text-white text-[10px] font-semibold flex items-center justify-center`}>
                          {u.initials}
                        </span>
                        {u.id}
                      </div>
                    </td>
                    <td className="py-2.5 pr-3 text-rose-600 font-semibold">{u.score}</td>
                    <td className="py-2.5 pr-3">{u.last}</td>
                    <td className="py-2.5 pr-3">{u.driver}</td>
                    <td className="py-2.5 pr-3 text-center">{u.sessions}</td>
                    <td className="py-2.5 pr-3">{u.drop}</td>
                    <td className="py-2.5">
                      <ChevronRight size={14} className="text-slate-400" />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <button className="mt-3 text-xs text-green-600 hover:text-green-700 font-medium flex items-center gap-1">
            View Full User List in This Cluster <ArrowRight size={12} />
          </button>
        </div>

        <div className="bg-slate-50 border border-slate-200 rounded-xl p-4">
          <h3 className="text-sm font-semibold text-slate-900 mb-2">
            How was this cluster created?
          </h3>
          <p className="text-xs text-slate-600 leading-relaxed">
            Clusters are derived from behavioural patterns in affected users using unsupervised learning (K-Means). See Model / Risk page for full details.
          </p>
          <button className="mt-3 text-xs text-green-600 hover:text-green-700 font-medium flex items-center gap-1">
            View Model / Risk <ArrowRight size={12} />
          </button>
        </div>
      </div>

      <div className="text-[11px] text-slate-500 flex items-center gap-1.5">
        <Info size={11} />
        All rates show % of users within this cluster unless stated otherwise.
      </div>
    </div>
  );
};

export default ClusterAnalysisPage;
