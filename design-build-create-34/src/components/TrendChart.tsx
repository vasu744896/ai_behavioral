import React from 'react';

const series = [
  { name: 'Health Records', color: '#3b82f6', base: 32 },
  { name: 'Appointments', color: '#f43f5e', base: 22 },
  { name: 'Previsit Actions', color: '#f97316', base: 16 },
  { name: 'Postvisit Actions', color: '#10b981', base: 11 },
  { name: 'Telehealth', color: '#14b8a6', base: 7 },
];

function generatePoints(base: number, seed: number) {
  const points: number[] = [];
  for (let i = 0; i < 30; i++) {
    const wobble = Math.sin((i + seed) * 0.7) * 2.2 + Math.cos((i + seed) * 0.3) * 1.5;
    points.push(Math.max(2, base + wobble));
  }
  return points;
}

const TrendChart: React.FC = () => {
  const width = 760;
  const height = 240;
  const padding = { top: 16, right: 16, bottom: 30, left: 36 };
  const innerW = width - padding.left - padding.right;
  const innerH = height - padding.top - padding.bottom;
  const maxY = 40;

  const xStep = innerW / 29;

  const buildPath = (values: number[]) => {
    return values
      .map((v, i) => {
        const x = padding.left + i * xStep;
        const y = padding.top + innerH - (v / maxY) * innerH;
        return `${i === 0 ? 'M' : 'L'} ${x.toFixed(1)} ${y.toFixed(1)}`;
      })
      .join(' ');
  };

  const yTicks = [0, 10, 20, 30, 40];

  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5 h-full">
      <h3 className="text-base font-semibold text-slate-900">Feature Usage Trend</h3>
      <p className="text-xs text-slate-500 mt-0.5">Daily unique users by feature group</p>

      <div className="mt-4 overflow-hidden">
        <svg viewBox={`0 0 ${width} ${height}`} className="w-full h-auto">
          {yTicks.map((t) => {
            const y = padding.top + innerH - (t / maxY) * innerH;
            return (
              <g key={t}>
                <line x1={padding.left} x2={width - padding.right} y1={y} y2={y} stroke="#f1f5f9" strokeWidth={1} />
                <text x={padding.left - 8} y={y + 3} fontSize="10" fill="#94a3b8" textAnchor="end">
                  {t}K
                </text>
              </g>
            );
          })}

          {['May 20', 'May 27', 'Jun 3', 'Jun 10', 'Jun 18'].map((label, i, arr) => {
            const x = padding.left + (i / (arr.length - 1)) * innerW;
            return (
              <text key={label} x={x} y={height - 10} fontSize="10" fill="#94a3b8" textAnchor="middle">
                {label}
              </text>
            );
          })}

          {series.map((s, idx) => (
            <path key={s.name} d={buildPath(generatePoints(s.base, idx * 3))} fill="none" stroke={s.color} strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round" />
          ))}
        </svg>
      </div>

      <div className="flex flex-wrap gap-x-4 gap-y-2 mt-3">
        {series.map((s) => (
          <div key={s.name} className="flex items-center gap-1.5 text-xs text-slate-600">
            <span className="h-2 w-2 rounded-full" style={{ backgroundColor: s.color }} />
            {s.name}
          </div>
        ))}
      </div>
    </div>
  );
};

export default TrendChart;
