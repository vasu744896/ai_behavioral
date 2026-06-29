import React from "react";
import {
  GitBranch,
  TrendingDown,
  Download,
  ChevronDown,
  LogOut,
  AlertOctagon,
  BarChart3,
  Lightbulb,
  Activity,
  Apple,
  BriefcaseMedical,
  Users as UsersIcon,
} from "lucide-react";

import { useAuth } from "@/contexts/AuthContext";
import { useNavigate } from "react-router-dom";
import DateRangeFilter from "./DateRangeFilter";

interface SidebarProps {
  active: string;
  dateRange?: { from: Date; to: Date };
  segment: string;
  device: string;
  language: string;
  sinceSignup: string;
  onDateRangeChange?: (range: { from: Date; to: Date } | undefined) => void;
  onSegmentChange?: (v: string) => void;
  onDeviceChange?: (v: string) => void;
  onLanguageChange?: (v: string) => void;
  onSinceSignupChange?: (v: string) => void;
}

const navItems = [
  { id: "executiveSummary", label: "Executive Summary", icon: GitBranch, disabled: false },
  { id: "journeys", label: "Patient Journey", icon: UsersIcon, disabled: false },
  { id: "dropoff", label: "Drop-off Analysis", icon: TrendingDown, disabled: false },
  { id: "features", label: "Feature Usage", icon: BarChart3, disabled: false },
  { id: "mychart", label: "Feature Adoption", icon: Activity, disabled: false },
  { id: "errors", label: "Error & Failures", icon: AlertOctagon, disabled: false },
  { id: "cluster", label: "Cluster Analysis", icon: Lightbulb, disabled: false },
  { id: "model-risk", label: "Model & Risk", icon: AlertOctagon, disabled: false },
  { id: "diabetes-details", label: "Diabetes Details", icon: Apple, disabled: false },
  { id: "patient-list", label: "Patient List", icon: UsersIcon, disabled: false },
  // { id: "patient-detail", label: "Patient Detail", icon: UsersIcon, disabled: false },
  { id: "chronic-conditions", label: "Chronic Conditions", icon: BriefcaseMedical, disabled: false }
];

const segmentOptions = [
  "All Age Groups",
  "0-17 Years",
  "18-34 Years",
  "35-49 Years",
  "50-64 Years",
  "65+ Years",
];

const deviceOptions = ["All Devices", "Android", "iOS"];

const languageOptions = ["All Languages", "English", "Arabic"];

const sinceSignupOptions = [
  "All Users",
  "New Users 0-7 Days",
  "Recent Users 8-30 Days",
  "Established Users 1-6 Months",
  "Long-term Users 6+ Months",
];

// Reusable styled select
interface FilterSelectProps {
  label: string;
  value: string;
  options: string[];
  onChange?: (v: string) => void;
}

const FilterSelect: React.FC<FilterSelectProps> = ({
  label,
  value,
  options,
  onChange,
}) => (
  <div className="mt-4">
    <label className="text-[11px] font-semibold text-slate-400 tracking-wide">
      {label}
    </label>
    <div className="relative mt-2">
      <select
        value={value}
        onChange={(e) => onChange?.(e.target.value)}
        className="w-full appearance-none bg-[#16383a] hover:bg-[#1b4143] text-slate-200 text-xs px-3 py-2.5 pr-8 rounded-lg cursor-pointer focus:outline-none focus:ring-2 focus:ring-emerald-500/40"
      >
        {options.map((opt) => (
          <option key={opt} value={opt} className="bg-[#0f2a2a] text-slate-200">
            {opt}
          </option>
        ))}
      </select>
      <ChevronDown
        size={14}
        className="pointer-events-none absolute right-3 top-1/2 -translate-y-1/2 text-slate-300"
      />
    </div>
  </div>
);

const Sidebar: React.FC<SidebarProps> = ({
  active,
  dateRange,
  segment,
  device,
  language,
  sinceSignup,
  onDateRangeChange,
  onSegmentChange,
  onDeviceChange,
  onLanguageChange,
  onSinceSignupChange,
}) => {
  const { user, signOut } = useAuth();
  const navigate = useNavigate();

  const email = user?.email ?? "";
  const initials = email ? email.charAt(0).toUpperCase() : "?";

  return (
    <aside className="w-64 min-h-screen bg-[#0f2a2a] text-white flex flex-col px-5 py-6 shrink-0">
      <div className="flex items-center gap-2 mb-8">
        <span className="text-2xl font-semibold tracking-tight text-white">
          Malafi
        </span>
        <span
          className="text-2xl font-semibold text-emerald-400"
          style={{ fontFamily: "serif" }}
        >
          ملفي
        </span>
      </div>

      <div className="text-[11px] font-semibold text-slate-400 tracking-widest mb-3">
        Behavioral analysis
      </div>

      <nav className="flex flex-col gap-1">
        {navItems.map((item) => {
          const Icon = item.icon;
          const isActive = active === item.id;
          const isDisabled = item.disabled;
          return (
            <button
              key={item.id}
              onClick={() => {
                if (item.disabled) return;
                const routes: Record<string, string> = {
                  paths: "/",
                  insight: "/insight",
                  dropoff: "/dropoff",
                  executiveSummary: "/executive-summary",
                  features: "/features",
                  errors: "/errors",
                  journeys: "/journeys",
                  mychart: "/mychart",
                  cluster: "/cluster",
                  "user-list": "/users",
                  "user-details": "/user-details", // Adjust as needed
                  "model-risk": "/model-risk", // Adjust as needed
                  "active-patients": "/active-patients", // Adjust as needed
                  "patient-detail": "/patient-detail", // Adjust as needed
                  "diabetes-details": "/diabetes-details", // Adjust as needed
                  "patient-list": "/patient-list", // Adjust as needed
                  "chronic-conditions": "/chronic-conditions" // Adjust as needed
                };

                navigate(routes[item.id] || "/");
              }}
              disabled={isDisabled}
              className={`flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm transition-colors text-left ${
                isActive
                  ? "bg-emerald-500/15 text-emerald-300 font-medium"
                  : isDisabled
                    ? "text-slate-500 cursor-not-allowed"
                    : "text-slate-300 hover:bg-white/5 hover:text-white"
              }`}
            >
              <Icon size={16} />
              <span>{item.label}</span>
            </button>
          );
        })}
      </nav>

      {/* <div className="mt-8">
        <label className="text-[11px] font-semibold text-slate-400 tracking-wide">
          Date Range
        </label>
        <div className="mt-2">
          <DateRangeFilter
            defaultRange={dateRange}
            onDateRangeChange={onDateRangeChange}
            className="w-full"
          />
        </div>
      </div> */}

      {/* <FilterSelect
        label="Age"
        value={segment}
        options={segmentOptions}
        onChange={onSegmentChange}
      />
      <FilterSelect
        label="Devices"
        value={device}
        options={deviceOptions}
        onChange={onDeviceChange}
      /> */}
      {/* <FilterSelect
        label="Language"
        value={language}
        options={languageOptions}
        onChange={onLanguageChange}
      /> */}
      {/* <FilterSelect
        label="Since Signup"
        value={sinceSignup}
        options={sinceSignupOptions}
        onChange={onSinceSignupChange}
      /> */}

      <div className="mt-auto pt-6">
        {user && (
          <div className="border-t border-white/10 pt-4">
            <div className="flex items-center gap-2.5">
              <div className="h-9 w-9 rounded-full bg-emerald-500 text-white flex items-center justify-center text-sm font-semibold shrink-0">
                {initials}
              </div>
              <div className="flex-1 min-w-0">
                <div className="text-xs font-medium text-white truncate">
                  {email}
                </div>
                <div className="text-[10px] text-slate-400">Signed in</div>
              </div>
              <button
                onClick={() => signOut()}
                title="Sign out"
                className="text-slate-400 hover:text-white transition-colors p-1 rounded-md hover:bg-white/5"
              >
                <LogOut size={14} />
              </button>
            </div>
          </div>
        )}
        <div className="pt-4 text-[10px] text-slate-500">
          © 2026 Malafi Health
        </div>
      </div>
    </aside>
  );
};

export default Sidebar;