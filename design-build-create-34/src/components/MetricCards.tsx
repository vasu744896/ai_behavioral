import React from 'react';
import { Users, LayoutGrid, CheckCircle2, TrendingUp, ArrowUp } from 'lucide-react';

const metrics = [
  {
    label: 'Active Users',
    value: '125,430',
    change: '8.7%',
    note: 'vs prior 30 days',
    icon: Users,
    color: 'from-emerald-50 to-emerald-100',
    iconBg: 'bg-emerald-100 text-emerald-600',
  },
  {
    label: 'Total Actions',
    value: '482,193',
    change: '11.2%',
    note: 'vs prior 30 days',
    icon: LayoutGrid,
    color: 'from-blue-50 to-blue-100',
    iconBg: 'bg-blue-100 text-blue-600',
  },
  {
    label: 'Features Used',
    value: '11 / 11',
    change: '',
    note: '100% of available',
    icon: CheckCircle2,
    color: 'from-violet-50 to-violet-100',
    iconBg: 'bg-violet-100 text-violet-600',
  },
  {
    label: 'Avg. Actions / User',
    value: '3.85',
    change: '6.1%',
    note: 'vs prior 30 days',
    icon: TrendingUp,
    color: 'from-amber-50 to-amber-100',
    iconBg: 'bg-amber-100 text-amber-600',
  },
];

const MetricCards: React.FC = () => {
  return (
    <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
      {metrics.map((m) => {
        const Icon = m.icon;
        return (
          <div
            key={m.label}
            className="bg-white rounded-xl border border-slate-200 p-4 hover:shadow-md transition-shadow cursor-pointer"
          >
            <div className="flex items-start gap-3">
              <div className={`h-10 w-10 rounded-lg flex items-center justify-center ${m.iconBg}`}>
                <Icon size={18} />
              </div>
              <div className="flex-1 min-w-0">
                <div className="text-xs font-medium text-slate-500">{m.label}</div>
                <div className="text-3xl font-semibold text-slate-900 mt-1 tracking-tight">{m.value}</div>
                <div className="flex items-center gap-1 mt-1 text-xs">
                  {m.change && (
                    <span className="flex items-center gap-0.5 text-emerald-600 font-medium">
                      <ArrowUp size={12} />
                      {m.change}
                    </span>
                  )}
                  <span className="text-slate-500">{m.note}</span>
                </div>
              </div>
            </div>
          </div>
        );
      })}
    </div>
  );
};

export default MetricCards;
