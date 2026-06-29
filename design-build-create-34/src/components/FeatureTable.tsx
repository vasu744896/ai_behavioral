import React from 'react';
import { format } from 'date-fns';
import {
  ShieldCheck,
  FileText,
  Calendar,
  ClipboardList,
  CheckCircle2,
  Video,
  MessageSquare,
  Pill,
  CreditCard,
  ArrowUp,
  ArrowDown,
  Info,
  Loader2,
  AlertCircle,
  Activity,
} from 'lucide-react';
import { useFeatureUsage } from '@/hooks/useFeatureUsage';

const ICON_MAP: Record<string, React.ComponentType<{ size?: number; className?: string }>> = {
  ShieldCheck,
  FileText,
  Calendar,
  ClipboardList,
  CheckCircle2,
  Video,
  MessageSquare,
  Pill,
  CreditCard,
};

const COLOR_MAP: Record<string, { bg: string; text: string; bar: string }> = {
  emerald: { bg: 'bg-emerald-50', text: 'text-emerald-700', bar: 'bg-emerald-500' },
  blue:    { bg: 'bg-blue-50',    text: 'text-blue-700',    bar: 'bg-blue-500' },
  rose:    { bg: 'bg-rose-50',    text: 'text-rose-700',    bar: 'bg-rose-500' },
  orange:  { bg: 'bg-orange-50',  text: 'text-orange-700',  bar: 'bg-orange-500' },
  indigo:  { bg: 'bg-indigo-50',  text: 'text-indigo-700',  bar: 'bg-indigo-500' },
  teal:    { bg: 'bg-teal-50',    text: 'text-teal-700',    bar: 'bg-teal-500' },
  lime:    { bg: 'bg-lime-50',    text: 'text-lime-700',    bar: 'bg-lime-500' },
  amber:   { bg: 'bg-amber-50',   text: 'text-amber-700',   bar: 'bg-amber-500' },
};

function formatNum(n: number): string {
  return n.toLocaleString('en-US');
}

const StatCard: React.FC<{ label: string; value: string; hint?: string }> = ({ label, value, hint }) => (
  <div className="bg-white rounded-xl border border-slate-200 p-4">
    <div className="text-xs text-slate-500 font-medium">{label}</div>
    <div className="text-2xl font-semibold text-slate-900 mt-1 tabular-nums">{value}</div>
    {hint && <div className="text-[11px] text-slate-400 mt-1">{hint}</div>}
  </div>
);

interface FeatureTableProps {
  dateRange?: { from: Date; to: Date };
}

const FeatureTable: React.FC<FeatureTableProps> = ({ dateRange }) => {
  const { groups, metrics, loading, error } = useFeatureUsage(dateRange);

  // Human-readable label for the active window — shown in card hints
  const rangeLabel = (() => {
    const isValid = (d?: Date) => d instanceof Date && !isNaN(d.getTime());
    if (dateRange && isValid(dateRange.from) && isValid(dateRange.to)) {
      return `${format(dateRange.from, 'MMM d')} – ${format(dateRange.to, 'MMM d, y')}`;
    }
    return 'all time';
  })();

  if (loading) {
    return (
      <div className="bg-white rounded-xl border border-slate-200 p-10 flex items-center justify-center">
        <Loader2 className="h-5 w-5 animate-spin text-slate-400" />
        <span className="ml-2 text-sm text-slate-500">Loading feature usage…</span>
      </div>
    );
  }

  if (error) {
    return (
      <div className="bg-white rounded-xl border border-rose-200 p-6 flex items-start gap-3">
        <AlertCircle className="h-5 w-5 text-rose-500 shrink-0 mt-0.5" />
        <div>
          <div className="text-sm font-semibold text-rose-700">Unable to load feature usage</div>
          <div className="text-xs text-rose-600 mt-1">{error}</div>
        </div>
      </div>
    );
  }

  if (!groups.length) {
    return (
      <div className="bg-white rounded-xl border border-slate-200 p-10 text-center">
        <Activity className="h-6 w-6 text-slate-400 mx-auto" />
        <div className="text-sm text-slate-600 mt-2">
          No feature usage data available for {rangeLabel}.
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-5">
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
        <StatCard
          label="Tracked Features"
          value={formatNum(metrics.uniqueFeatures)}
          hint="Distinct actions monitored"
        />
        <StatCard
          label="Total Actions"
          value={formatNum(metrics.totalActions)}
          hint={`Across all features (${rangeLabel})`}
        />
        <StatCard
          label="Active Users"
          value={formatNum(metrics.totalUsers)}
          hint="Sum across features"
        />
        <StatCard
          label="Avg. Trend"
          value={`${metrics.avgTrend >= 0 ? '+' : ''}${metrics.avgTrend.toFixed(1)}%`}
          hint="Vs. prior period"
        />
      </div>

      <div className="bg-white rounded-xl border border-slate-200 p-5">
        <div className="flex items-center gap-2 mb-4">
          <h2 className="text-base font-semibold text-slate-900">Feature Usage Overview</h2>
          <Info size={14} className="text-slate-400" />          
        </div>

        <div className="hidden md:grid grid-cols-12 gap-3 text-[11px] font-medium text-slate-500 uppercase tracking-wide pb-3 border-b border-slate-100">
          <div className="col-span-3">Feature Group</div>
          <div className="col-span-3">Action</div>
          <div className="col-span-1 text-right">Users</div>
          <div className="col-span-2">% of Users</div>
          <div className="col-span-1 text-right">Actions</div>
          <div className="col-span-2 text-right">Trend</div>
        </div>

        <div className="divide-y divide-slate-100">
          {groups.map((g) => {
            const Icon = ICON_MAP[g.icon] ?? Activity;
            const color = COLOR_MAP[g.color] ?? COLOR_MAP.emerald;
            return (
              <div key={g.name} className="py-3">
                {g.rows.map((row, ri) => (
                  <div
                    key={row.id}
                    className="grid grid-cols-1 md:grid-cols-12 gap-3 py-2 items-center hover:bg-slate-50 rounded-lg px-1 transition-colors"
                  >
                    <div className="md:col-span-3 flex items-center gap-2">
                      {ri === 0 ? (
                        <>
                          <div className={`h-7 w-7 rounded-lg flex items-center justify-center ${color.bg} ${color.text}`}>
                            <Icon size={14} />
                          </div>
                          <span className={`text-sm font-medium ${color.text}`}>{g.name}</span>
                        </>
                      ) : (
                        <span className="md:pl-9 text-xs text-slate-400">↳ same group</span>
                      )}
                    </div>
                    <div className="md:col-span-3 font-mono text-xs text-slate-700 break-all">{row.action_name}</div>
                    <div className="md:col-span-1 text-right text-sm text-slate-700 tabular-nums">
                      {formatNum(row.users)}
                    </div>
                    <div className="md:col-span-2">
                      <div className="flex items-center gap-2">
                        <span className="text-xs text-slate-600 tabular-nums w-10">
                          {Number(row.percent).toFixed(1)}%
                        </span>
                        <div className="flex-1 h-1.5 bg-slate-100 rounded-full overflow-hidden">
                          <div
                            className={`h-full rounded-full ${
                              row.is_positive_metric ? color.bar : 'bg-rose-400'
                            }`}
                            style={{ width: `${Math.min(Number(row.percent), 100)}%` }}
                          />
                        </div>
                      </div>
                    </div>
                    <div className="md:col-span-1 text-right text-sm text-slate-700 tabular-nums">
                      {formatNum(row.actions_count)}
                    </div>
                    <div className="md:col-span-2 flex items-center md:justify-end gap-1 text-xs font-medium tabular-nums">
                      {Number(row.trend_pct) >= 0 ? (
                        <span className="flex items-center gap-0.5 text-emerald-600">
                          <ArrowUp size={12} /> {Number(row.trend_pct).toFixed(1)}%
                        </span>
                      ) : (
                        <span className="flex items-center gap-0.5 text-rose-500">
                          <ArrowDown size={12} /> {Math.abs(Number(row.trend_pct)).toFixed(1)}%
                        </span>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
};

export default FeatureTable;