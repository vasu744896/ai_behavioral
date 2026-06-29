import React, { useState } from "react";
import { format, subDays } from "date-fns";
import { Info, LogIn, Loader2 } from "lucide-react";
import Sidebar from "./Sidebar";
import AuthModal from "./AuthModal";
import LandingGate from "./LandingGate";
import SavedViewsMenu, { ViewConfig } from "./SavedViewsMenu";
import UserPathPage from "./UserPathPage";
import DropoffPage from "./DropoffPage";
import ErrorFailuresPage from "./ErrorFailuresPage";
import FeatureTable from "./FeatureTable";
import InsightDetailPage from "./InsightDetailPage";
import MyChartAdoptionPage from "./MyChartAdoptionPage";
import ClusterAnalysisPage from "./ClusterAnalysisPage";
import { Button } from "@/components/ui/button";
import { useAuth } from "@/contexts/AuthContext";
import { useNavigate, useLocation } from "react-router-dom";
import { Routes, Route } from "react-router-dom";
import UserListPage from "./UserListPage";
import UserDetailPage from "./UserDetailPage";
import ModelRiskPage from "./ModelRiskPage";
import ExecutiveDashboardPage from "./ExecutiveDashboardPage";
import EngageUsersPage from "./EnageUsersPage";
import CareGapsOverviewPage from "./CareGapsOverviewPage";
import PatientDetailPage from "./PatientDetailPage";
import DiabetesDetailPage from "./DiabetesDetailPage";
import PatientListPage from "./PatientListPage";
import ActiveUsersPage from "./ActiveUsersPage";
import ChronicConditionsPage from "./ChronicConditionsPage";

const tabMeta: Record<string, { title: string; subtitle: string }> = {
  paths: {
    title: "Executive Summary",
    subtitle:
      "Real-time insights into patient behavior, engagement and application performance.",
  },
  executiveSummary: {
    title: "Executive Summary",
    subtitle:
      "Real-time insights into patient behavior, engagement and application performance.",
  },
  dropoff: {
    title: "Drop-off Analysis",
    subtitle: "Where Patients abandon their journey",
  },
  features: {
    title: "Feature Usage",
    subtitle: "Adoption, volume, and trend for every tracked feature action.",
  },
  insight: {
    title: "Insight Detail",
    subtitle:
      "Deep-dive view into a single drop-off insight with supporting analytics.",
  },
  errors: {
    title: "Error & Failures",
    subtitle:
      "Monitor and analyze errors, API failures, and timeout events across the Malafi platform.",
  },
  journeys: {
    title: "Patient Journey",
    subtitle: "Detailed analysis of patient journey patterns and flows.",
  },
  mychart: {
    title: "Feature Adoption Dashboard",
    subtitle: "Track patient adoption of features across the patient journey.",
  },
  cluster: {
    title: "Cluster Analysis",
    subtitle:
      "Explore behavioural clusters and intervention opportunities for affected patients.",
  },
  users: {
    title: "Patient User List (Who is Affected?)",
    subtitle:
      "High risk patients most likely to drop off and recommended for intervention, ranked by predicted risk.",
  },
  "user-details": {
    title: "Patient Detail (Why this patient?) ",
    subtitle: "Detailed behavioural and model explanation for this patient.",
  },
  "model-risk": {
    title: "Model & Risk (Who is at Risk?)",
    subtitle:
      "Model performance, key drivers and patients at highest risk of dropping off.",
  },
  "active-patients": {
    title: "Active Patients",
    subtitle: "List of currently active patients and their engagement metrics.",
  },
  "engage-users": {
    title: "Engage Patients",
    subtitle:
      "Recommended actions to re-engage high-risk patients and reduce drop-offs.",
  },
  "patient-detail": {
    title: "Patient Detail",
    subtitle:
      "Comprehensive view of a patient's health data, engagement, and risk factors.",
  },
  "diabetes-details": {
    title: "Diabetes Details",
    subtitle:
      "Detailed information about a patient's diabetes management and treatment.",
  },
  "patient-list": {
    title: "Patient List",
    subtitle:
      "Overview of all patients with key metrics and risk stratification.",
  },
  "chronic-conditions": {
    title: "Chronic Conditions Impact Analysis",
    subtitle:
      "Shows whether patient journeys are working by connecting feature engagement to missed appointments, care-gap closure, medication adherence and follow-up completion.",
  },
};

const AppLayout: React.FC = () => {
  const navigate = useNavigate();
  const location = useLocation();
  const [randomDate] = useState(() => {
    const d = new Date();
    const randomMinutes = Math.floor(Math.random() * (39 - 30 + 1)) + 30;
    d.setMinutes(d.getMinutes() - randomMinutes);
    return d;
  });

  const active = location.pathname.replace("/", "") || "/executive-summary";
  // const [selectedDateRange, setSelectedDateRange] = useState<{ from: Date; to: Date } | undefined>(() => ({
  //   from: subDays(new Date(), 30),
  //   to: new Date(),
  // }));
  const [dateRangeLabel, setDateRangeLabel] = useState("april2026");
  const [dateRange, setDateRange] = useState<{ from: Date; to: Date }>(() => ({
    from: new Date(2026, 3, 1),
    to: new Date(2026, 3, 30),
  }));

  const [segment, setSegment] = useState("All Age Groups");
  const [device, setDevice] = useState("All Devices");
  const [language, setLanguage] = useState("All Languages");
  const [sinceSignup, setSinceSignup] = useState("Any time");
  const [authOpen, setAuthOpen] = useState(false);
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <div className="min-h-screen bg-slate-50 flex items-center justify-center">
        <Loader2 className="h-6 w-6 animate-spin text-slate-500" />
      </div>
    );
  }

  if (!user) {
    return (
      <>
        <LandingGate onSignIn={() => setAuthOpen(true)} />
        <AuthModal open={authOpen} onOpenChange={setAuthOpen} />
      </>
    );
  }

  const meta = tabMeta[active] ?? tabMeta.paths;

  const routes: Record<string, string> = {
    paths: "/",
    dropoff: "/dropoff",
    insight: "/insight",
    features: "/features",
    errors: "/errors",
    journeys: "/journeys",
    "model-risk": "/model-risk",
    executiveSummary: "/executive-summary",
    "active-patients": "/active-patients",
    "diabetes-details": "/diabetes-details",
    "patient-list": "/patient-list",
    "patient-detail": "/patient-detail",
  };

  const formatRangeLabel = (range?: { from?: Date; to?: Date }) => {
    alert(range);
    if (!range || !range.from) return "All time";
    // Check if from and to are valid dates
    const isValid = (d?: Date) => d instanceof Date && !isNaN(d.getTime());
    if (range.to && isValid(range.from) && isValid(range.to)) {
      return `${format(range.from, "MMM d, y")} – ${format(range.to, "MMM d, y")}`;
    }
    if (isValid(range.from)) {
      return format(range.from, "MMM d, y");
    }
    return "All time";
  };

  const parseSavedDateRange = (label: string) => {
    const now = new Date();

    if (label === "Last 7 days") return { from: subDays(now, 7), to: now };
    if (label === "Last 14 days") return { from: subDays(now, 14), to: now };
    if (label === "Last 30 days") return { from: subDays(now, 30), to: now };
    if (label === "Last 60 days") return { from: subDays(now, 60), to: now };
    if (label === "Last 90 days") return { from: subDays(now, 90), to: now };
    if (label === "April 1st – 30th, 2026")
      return { from: new Date(2026, 3, 1), to: new Date(2026, 3, 30) };
    return undefined;
  };

  const handleLoadView = (config: ViewConfig) => {
    if (config.dateRange) {
      setDateRangeLabel(config.dateRange);
      const parsed = parseSavedDateRange(config.dateRange);
      if (parsed) setDateRange(parsed); // ← was setSelectedDateRange
    }
    if (config.segment) setSegment(config.segment);
    if (config.device) setDevice(config.device);
    if (config.language) setLanguage(config.language);
    if (config.sinceSignup) setSinceSignup(config.sinceSignup);
    if (config.active && tabMeta[config.active]) {
      navigate(routes[config.active] || "/");
    }
  };

  return (
    <div className="min-h-screen bg-slate-50 flex">
      <Sidebar
        active={active}
        dateRange={dateRange}
        onDateRangeChange={(r) => r && setDateRange(r)}
        segment={segment}
        device={device}
        language={language}
        sinceSignup={sinceSignup}
        onSegmentChange={setSegment}
        onLanguageChange={setLanguage}
        onSinceSignupChange={setSinceSignup}
        onDeviceChange={setDevice}
      />

      <main className="flex-1 px-6 lg:px-8 py-6 overflow-x-hidden">
        <div className="flex items-start justify-between mb-6 flex-wrap gap-3">
          <div>
            <h1 className="text-2xl lg:text-3xl font-semibold text-slate-900 tracking-tight">
              {meta.title}
            </h1>
            <p className="text-sm text-slate-500 mt-1">{meta.subtitle}</p>
          </div>
          <div className="flex items-center gap-3 flex-wrap">
            <div className="text-xs text-slate-600 bg-white border border-slate-200 rounded-lg px-3 py-1.5">
              Last Updated: {randomDate.toLocaleString()}
            </div>
            <SavedViewsMenu
              currentConfig={{ dateRange: dateRangeLabel, segment, active }}
              onLoad={handleLoadView}
            />
            <Button
              onClick={() => setAuthOpen(true)}
              variant="outline"
              size="sm"
              className="gap-1.5"
            >
              <LogIn size={14} />
              Account
            </Button>
          </div>
        </div>

        <Routes>
          <Route
            path="/"
            element={<ExecutiveDashboardPage dateRange={dateRange} />}
          />
          <Route path="/dropoff" element={<DropoffPage />} />
          <Route
            path="/executive-summary"
            element={<ExecutiveDashboardPage dateRange={dateRange} />}
          />
          <Route
            path="/features"
            element={<FeatureTable dateRange={dateRange} />}
          />
          <Route
            path="/errors"
            element={<ErrorFailuresPage dateRange={dateRange} />}
          />
          <Route
            path="/insight"
            element={<InsightDetailPage onBack={() => navigate("/dropoff")} />}
          />
          <Route
            path="/journeys"
            element={<UserPathPage dateRange={dateRange} />}
          />
          <Route
            path="/mychart"
            element={<MyChartAdoptionPage dateRange={dateRange} />}
          />
          <Route
            path="/cluster"
            element={<ClusterAnalysisPage dateRange={dateRange} />}
          />
          <Route
            path="users"
            element={<UserListPage dateRange={dateRange} />}
          />

          <Route
            path="user-details"
            element={<UserDetailPage dateRange={dateRange} />}
          />
          <Route
            path="model-risk"
            element={<ModelRiskPage dateRange={dateRange} />}
          />
          <Route
            path="/chronic-conditions"
            element={<ChronicConditionsPage />}
          />
          <Route
            path="/engage-users"
            element={<EngageUsersPage dateRange={dateRange} />}
          />
          <Route path="/patient-detail" element={<PatientDetailPage />} />
          <Route path="/diabetes-details" element={<DiabetesDetailPage />} />
          <Route path="/patient-list" element={<PatientListPage />} />
          <Route
            path="/active-patients"
            element={<ActiveUsersPage dateRange={dateRange} />}
          />
        </Routes>

        <div className="flex items-center justify-between mt-8 pt-4 border-t border-slate-200 text-[11px] text-slate-500 flex-wrap gap-2">
          <span>All times shown in Arabia Standard Time (GMT+3)</span>
          <span>
            Metrics are approximate and may not add up due to rounding.
          </span>
        </div>
      </main>

      <AuthModal open={authOpen} onOpenChange={setAuthOpen} />
    </div>
  );
};

export default AppLayout;
