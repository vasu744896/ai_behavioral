import React from 'react';
import { Button } from '@/components/ui/button';
import { BarChart3, Lock, Shield, Activity } from 'lucide-react';

interface LandingGateProps {
  onSignIn: () => void;
}

const LandingGate: React.FC<LandingGateProps> = ({ onSignIn }) => {
  return (
    <div className="min-h-screen bg-gradient-to-br from-[#0f2a2a] via-[#123535] to-[#0f2a2a] text-white flex items-center justify-center px-6">
      <div className="max-w-4xl w-full grid md:grid-cols-2 gap-10 items-center">
        <div>
          <div className="flex items-center gap-2 mb-6">
            <span className="text-2xl font-semibold">Malafi</span>
            <span className="text-2xl font-semibold text-emerald-400" style={{ fontFamily: 'serif' }}>
              ملفي
            </span>
          </div>
          <h1 className="text-4xl lg:text-5xl font-semibold tracking-tight leading-tight">
            Healthcare analytics, unlocked.
          </h1>
          <p className="mt-4 text-slate-300 leading-relaxed">
            Sign in to access feature usage dashboards, user journey insights, notification performance, and retention
            metrics across the Malafi platform.
          </p>

          <div className="mt-8 flex gap-3">
            <Button onClick={onSignIn} className="bg-emerald-500 hover:bg-emerald-600 text-white">
              Sign In to Continue
            </Button>
            <Button
              onClick={onSignIn}
              variant="outline"
              className="border-white/20 bg-white/5 text-white hover:bg-white/10 hover:text-white"
            >
              Create Account
            </Button>
          </div>

          <div className="mt-10 flex items-center gap-2 text-xs text-slate-400">
            <Lock size={14} />
            Protected area — authorized staff only
          </div>
        </div>

        <div className="space-y-3">
          {[
            { icon: BarChart3, title: 'Feature Usage', desc: '11 feature groups tracked in real time' },
            { icon: Activity, title: 'User Journeys', desc: 'Top paths & drop-off points' },
            { icon: Shield, title: 'Secure Access', desc: 'Email + password authentication' },
          ].map((f) => {
            const Icon = f.icon;
            return (
              <div key={f.title} className="bg-white/5 border border-white/10 rounded-xl p-4 flex items-start gap-3">
                <div className="h-10 w-10 rounded-lg bg-emerald-500/15 text-emerald-300 flex items-center justify-center">
                  <Icon size={18} />
                </div>
                <div>
                  <div className="text-sm font-semibold">{f.title}</div>
                  <div className="text-xs text-slate-400 mt-0.5">{f.desc}</div>
                </div>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
};

export default LandingGate;
