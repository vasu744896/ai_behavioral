import { useEffect, useMemo, useState } from 'react';
import { supabase } from '@/lib/supabase';

export interface FunnelStep {
  id: number;
  step_order: number;
  step_name: string;
  users: number;
  dropoff_pct: number;
}

export interface DropoffScreen {
  id: number;
  screen_name: string;
  users_affected: number;
  dropoff_pct: number;
  reason: string | null;
  severity: 'high' | 'medium' | 'low';
}

export interface DropoffMetrics {
  overallDropPct: number;
  usersLost: number;
  criticalScreens: number;
  biggestStep: { from: string; to: string; pct: number } | null;
}

export function useDropoffData() {
  const [steps, setSteps] = useState<FunnelStep[]>([]);
  const [screens, setScreens] = useState<DropoffScreen[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchAll = async () => {
    setLoading(true);
    setError(null);
    const [stepsRes, screensRes] = await Promise.all([
      supabase.from('funnel_steps').select('*').order('step_order', { ascending: true }),
      supabase.from('dropoff_screens').select('*').order('dropoff_pct', { ascending: false }),
    ]);

    if (stepsRes.error) {
      setError(stepsRes.error.message);
    } else if (screensRes.error) {
      setError(screensRes.error.message);
    } else {
      setSteps((stepsRes.data ?? []) as FunnelStep[]);
      setScreens((screensRes.data ?? []) as DropoffScreen[]);
    }
    setLoading(false);
  };

  useEffect(() => {
    fetchAll();
  }, []);

  const metrics: DropoffMetrics = useMemo(() => {
    if (!steps.length) {
      return { overallDropPct: 0, usersLost: 0, criticalScreens: 0, biggestStep: null };
    }
    const first = steps[0].users;
    const last = steps[steps.length - 1].users;
    const lost = first - last;
    const overallDrop = first ? (lost / first) * 100 : 0;

    let biggest: DropoffMetrics['biggestStep'] = null;
    for (let i = 1; i < steps.length; i++) {
      const pct = Number(steps[i].dropoff_pct ?? 0);
      if (!biggest || pct > biggest.pct) {
        biggest = { from: steps[i - 1].step_name, to: steps[i].step_name, pct };
      }
    }

    const critical = screens.filter((s) => s.severity === 'high').length;

    return {
      overallDropPct: Math.round(overallDrop * 10) / 10,
      usersLost: lost,
      criticalScreens: critical,
      biggestStep: biggest,
    };
  }, [steps, screens]);

  return { steps, screens, metrics, loading, error, refetch: fetchAll };
}
