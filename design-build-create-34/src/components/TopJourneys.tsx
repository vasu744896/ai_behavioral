import React from 'react';

const journeys = [
  { steps: ['Login', 'Health Records', 'Appointments'], pct: '24.8%' },
  { steps: ['Login', 'Appointments', 'Previsit Actions'], pct: '18.7%' },
  { steps: ['Login', 'Notifications', 'Health Records'], pct: '14.3%' },
  { steps: ['Login', 'Telehealth', 'Postvisit Actions'], pct: '9.6%' },
  { steps: ['Login', 'Messaging', 'Appointments'], pct: '8.2%' },
];

const TopJourneys: React.FC = () => {
  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 h-full">
      <h3 className="text-base font-semibold text-slate-900">Top User Journeys</h3>
      <p className="text-xs text-slate-500 mt-0.5">Most common paths (last 30 days)</p>

      <div className="mt-4 space-y-3">
        {journeys.map((j, i) => (
          <div key={i} className="flex items-center gap-3 py-2 hover:bg-slate-50 rounded-lg px-2 transition-colors">
            <div className="h-6 w-6 rounded-full bg-slate-100 text-slate-700 flex items-center justify-center text-xs font-semibold">
              {i + 1}
            </div>
            <div className="flex-1 flex flex-wrap items-center gap-1 text-sm text-slate-700">
              {j.steps.map((s, si) => (
                <React.Fragment key={si}>
                  <span>{s}</span>
                  {si < j.steps.length - 1 && <span className="text-slate-400">→</span>}
                </React.Fragment>
              ))}
            </div>
            <span className="text-sm font-semibold text-emerald-600 tabular-nums">{j.pct}</span>
          </div>
        ))}
      </div>
    </div>
  );
};

export default TopJourneys;
