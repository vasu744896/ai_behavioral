import React from "react";
import {
  ArrowLeft,
  Phone,
  Mail,
  Calendar,
  Pill,
  Activity,
  Heart,
  AlertTriangle,
  FileText,
  MessageSquare,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { useNavigate } from "react-router-dom";
import ChronicConditionsList from "./ChronicConditionsList";

const vitals = [
  { label: "Blood Pressure", value: "138 / 86", unit: "mmHg", tone: "text-amber-600", icon: Heart },
  { label: "Heart Rate", value: "78", unit: "bpm", tone: "text-emerald-600", icon: Activity },
  { label: "HbA1c", value: "7.8", unit: "%", tone: "text-rose-600", icon: Activity },
  { label: "BMI", value: "29.4", unit: "kg/m²", tone: "text-amber-600", icon: Activity },
];

const medications = [
  { name: "Metformin", dose: "1000 mg", freq: "Twice daily", adherence: 92 },
  { name: "Lisinopril", dose: "20 mg", freq: "Once daily", adherence: 78 },
  { name: "Atorvastatin", dose: "40 mg", freq: "Once daily", adherence: 88 },
  { name: "Aspirin", dose: "81 mg", freq: "Once daily", adherence: 95 },
];

const timeline = [
  { date: "2026-04-22", type: "Visit", description: "Endocrinology follow-up · HbA1c discussed", tone: "bg-emerald-500" },
  { date: "2026-04-12", type: "Lab", description: "Lipid panel, HbA1c, BMP completed", tone: "bg-sky-500" },
  { date: "2026-03-30", type: "Refill", description: "Metformin 90-day refill", tone: "bg-violet-500" },
  { date: "2026-03-15", type: "Message", description: "Patient reported blurry vision", tone: "bg-amber-500" },
  { date: "2026-02-28", type: "Visit", description: "Annual wellness exam", tone: "bg-emerald-500" },
];

const PatientDetailPage: React.FC = () => {
  const navigate = useNavigate();

  return (
    <div className="space-y-5">
      <div className="flex items-center gap-2">
        <Button variant="ghost" size="sm" onClick={() => navigate("/patient-list")} className="gap-1.5">
          <ArrowLeft size={14} /> Back to Patient List
        </Button>
      </div>

      {/* Patient header */}
      <div className="bg-white border border-slate-200 rounded-xl p-5">
        <div className="flex items-start gap-4 flex-wrap">
          <div className="h-16 w-16 rounded-full bg-gradient-to-br from-emerald-400 to-emerald-600 text-white flex items-center justify-center text-xl font-semibold">
            AA
          </div>
          <div className="flex-1 min-w-[200px]">
            <div className="flex items-center gap-2 flex-wrap">
              <h2 className="text-xl font-semibold text-slate-900">Ahmed Al-Sayed</h2>
              <Badge variant="outline" className="bg-rose-50 text-rose-700 border-rose-200">
                <AlertTriangle size={10} className="mr-1" /> Critical
              </Badge>
              <Badge variant="outline" className="bg-slate-50 text-slate-600 border-slate-200">
                MRN-100482
              </Badge>
            </div>
            <div className="text-sm text-slate-600 mt-1">
              58 years · Male · Type 2 Diabetes, Hypertension, Hyperlipidemia
            </div>
            <div className="flex items-center gap-4 mt-3 text-xs text-slate-500 flex-wrap">
              <span className="flex items-center gap-1.5"><Phone size={12} /> +966 50 123 4567</span>
              <span className="flex items-center gap-1.5"><Mail size={12} /> ahmed.alsayed@example.com</span>
              <span className="flex items-center gap-1.5"><Calendar size={12} /> DOB: 1967-08-14</span>
            </div>
          </div>
          <div className="flex flex-col items-end gap-2">
            <div className="text-right">
              <div className="text-xs text-slate-500">Risk Score</div>
              <div className="text-3xl font-semibold text-rose-600">87</div>
            </div>
            <div className="flex gap-2">
              <Button size="sm" variant="outline" className="gap-1.5">
                <MessageSquare size={14} /> Message
              </Button>
              <Button size="sm" className="gap-1.5 bg-emerald-600 hover:bg-emerald-700">
                <Calendar size={14} /> Schedule
              </Button>
            </div>
          </div>
        </div>
      </div>

      {/* Vitals */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        {vitals.map((v) => {
          const Icon = v.icon;
          return (
            <div key={v.label} className="bg-white border border-slate-200 rounded-xl p-4">
              <div className="flex items-center justify-between">
                <div className="text-xs text-slate-500">{v.label}</div>
                <Icon size={14} className="text-slate-400" />
              </div>
              <div className="mt-2 flex items-baseline gap-1">
                <span className={`text-2xl font-semibold ${v.tone}`}>{v.value}</span>
                <span className="text-xs text-slate-500">{v.unit}</span>
              </div>
            </div>
          );
        })}
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        {/* Medications */}
        <div className="bg-white border border-slate-200 rounded-xl p-5">
          <div className="flex items-center gap-2 mb-4">
            <Pill size={16} className="text-emerald-600" />
            <h3 className="text-base font-semibold text-slate-900">Active Medications</h3>
          </div>
          <div className="space-y-3">
            {medications.map((m) => (
              <div key={m.name} className="flex items-center justify-between p-3 rounded-lg bg-slate-50">
                <div>
                  <div className="text-sm font-medium text-slate-900">{m.name}</div>
                  <div className="text-xs text-slate-500">{m.dose} · {m.freq}</div>
                </div>
                <div className="text-right">
                  <div className="text-xs text-slate-500">Adherence</div>
                  <div className={`text-sm font-semibold ${m.adherence >= 90 ? "text-emerald-600" : m.adherence >= 80 ? "text-amber-600" : "text-rose-600"}`}>
                    {m.adherence}%
                  </div>
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Timeline */}
        <div className="bg-white border border-slate-200 rounded-xl p-5">
          <div className="flex items-center gap-2 mb-4">
            <FileText size={16} className="text-emerald-600" />
            <h3 className="text-base font-semibold text-slate-900">Recent Activity</h3>
          </div>
          <div className="space-y-3">
            {timeline.map((t, i) => (
              <div key={i} className="flex gap-3">
                <div className="flex flex-col items-center">
                  <div className={`h-2.5 w-2.5 rounded-full ${t.tone} mt-1.5`} />
                  {i < timeline.length - 1 && <div className="w-px flex-1 bg-slate-200 mt-1" />}
                </div>
                <div className="flex-1 pb-3">
                  <div className="flex items-center gap-2 flex-wrap">
                    <Badge variant="outline" className="text-[10px]">{t.type}</Badge>
                    <span className="text-xs text-slate-500">{t.date}</span>
                  </div>
                  <div className="text-sm text-slate-700 mt-0.5">{t.description}</div>
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>

      <ChronicConditionsList />
    </div>
  );
};

export default PatientDetailPage;
