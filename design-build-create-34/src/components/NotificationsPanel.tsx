import React from 'react';
import { ArrowUp, FlaskConical, Calendar, MessageSquare, Bell, Circle, Smartphone, Monitor, MessageCircle, Mail, Eye, CalendarPlus, Reply, RefreshCw, MoreHorizontal } from 'lucide-react';

const notifTypes = [
  { label: 'Lab Results', icon: FlaskConical, color: 'text-blue-500', value: '28.6%' },
  { label: 'Appointments', icon: Calendar, color: 'text-rose-500', value: '32.1%' },
  { label: 'Messages', icon: MessageSquare, color: 'text-teal-500', value: '18.7%' },
  { label: 'General', icon: Bell, color: 'text-amber-500', value: '12.6%' },
  { label: 'Other', icon: Circle, color: 'text-slate-400', value: '8.0%' },
];

const channels = [
  { label: 'Push', icon: Smartphone, color: 'text-blue-500', value: '58.2%' },
  { label: 'In-app', icon: Monitor, color: 'text-indigo-500', value: '24.6%' },
  { label: 'SMS', icon: MessageCircle, color: 'text-emerald-500', value: '10.5%' },
  { label: 'Email', icon: Mail, color: 'text-rose-500', value: '6.7%' },
];

const actions = [
  { label: 'Viewed Content', icon: Eye, color: 'text-slate-600', value: '62.3%' },
  { label: 'Booked Appointment', icon: CalendarPlus, color: 'text-rose-500', value: '14.8%' },
  { label: 'Replied / Messaged', icon: Reply, color: 'text-teal-500', value: '9.7%' },
  { label: 'Requested Refill', icon: RefreshCw, color: 'text-lime-500', value: '6.1%' },
  { label: 'Other Actions', icon: MoreHorizontal, color: 'text-slate-400', value: '7.1%' },
];

const Donut: React.FC = () => {
  const opened = 72.6;
  const ignored = 27.4;
  const radius = 42;
  const circumference = 2 * Math.PI * radius;
  const openedStroke = (opened / 100) * circumference;
  const ignoredStroke = (ignored / 100) * circumference;

  return (
    <div className="flex items-center gap-4">
      <svg width="110" height="110" viewBox="0 0 110 110" className="-rotate-90">
        <circle cx="55" cy="55" r={radius} fill="none" stroke="#f1f5f9" strokeWidth="14" />
        <circle
          cx="55"
          cy="55"
          r={radius}
          fill="none"
          stroke="#10b981"
          strokeWidth="14"
          strokeDasharray={`${openedStroke} ${circumference}`}
          strokeLinecap="butt"
        />
        <circle
          cx="55"
          cy="55"
          r={radius}
          fill="none"
          stroke="#f43f5e"
          strokeWidth="14"
          strokeDasharray={`${ignoredStroke} ${circumference}`}
          strokeDashoffset={-openedStroke}
          strokeLinecap="butt"
        />
      </svg>
      <div className="space-y-1.5">
        <div className="flex items-center gap-2">
          <span className="h-2 w-2 rounded-full bg-emerald-500" />
          <span className="text-sm font-semibold text-slate-800">72.6%</span>
          <span className="text-xs text-slate-500">Opened</span>
        </div>
        <div className="flex items-center gap-2">
          <span className="h-2 w-2 rounded-full bg-rose-500" />
          <span className="text-sm font-semibold text-slate-800">27.4%</span>
          <span className="text-xs text-slate-500">Ignored</span>
        </div>
      </div>
    </div>
  );
};

const Section: React.FC<{ title: string; items: typeof notifTypes }> = ({ title, items }) => (
  <div>
    <div className="text-xs font-semibold text-slate-700 mb-2.5">{title}</div>
    <div className="space-y-2">
      {items.map((it) => {
        const Icon = it.icon;
        return (
          <div key={it.label} className="flex items-center justify-between text-sm">
            <div className="flex items-center gap-2">
              <Icon size={14} className={it.color} />
              <span className="text-slate-700">{it.label}</span>
            </div>
            <span className="text-slate-600 tabular-nums font-medium">{it.value}</span>
          </div>
        );
      })}
    </div>
  </div>
);

const NotificationsPanel: React.FC = () => {
  return (
    <div className="bg-white rounded-xl border border-slate-200 p-5">
      <h3 className="text-base font-semibold text-slate-900 mb-4">Notifications Insights</h3>

      <div className="pb-4 border-b border-slate-100">
        <div className="text-xs text-slate-500">Total Notifications</div>
        <div className="text-3xl font-semibold text-slate-900 mt-1">96,543</div>
        <div className="flex items-center gap-1 mt-1 text-xs">
          <span className="flex items-center gap-0.5 text-emerald-600 font-medium">
            <ArrowUp size={12} />
            11.7%
          </span>
          <span className="text-slate-500">vs prior 30 days</span>
        </div>
      </div>

      <div className="py-4 border-b border-slate-100">
        <div className="text-xs font-semibold text-slate-700 mb-3">Opened vs Ignored</div>
        <Donut />
      </div>

      <div className="py-4 border-b border-slate-100">
        <Section title="By Notification Type" items={notifTypes} />
      </div>

      <div className="py-4 border-b border-slate-100">
        <Section title="By Channel" items={channels} />
      </div>

      <div className="pt-4">
        <Section title="Actions Taken After Notification" items={actions} />
      </div>
    </div>
  );
};

export default NotificationsPanel;
