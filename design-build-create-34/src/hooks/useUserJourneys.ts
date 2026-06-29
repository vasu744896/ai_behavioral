import { useEffect, useMemo, useState } from 'react';
import { supabase } from '@/lib/supabase';

export interface UserJourney {
  id: number;
  path_steps: string[];
  users: number;
  share_pct: number;
  avg_duration_seconds: number;
  conversion_rate: number;
  created_at: string;
}

export interface UserJourneyMetrics {
  totalPaths: number;
  totalUsers: number;
  avgConversion: number;
  avgDurationLabel: string;
}

function formatDuration(seconds: number): string {
  if (!seconds || seconds <= 0) return '0s';
  const m = Math.floor(seconds / 60);
  const s = Math.floor(seconds % 60);
  if (m === 0) return `${s}s`;
  return `${m}m ${s.toString().padStart(2, '0')}s`;
}

export function useUserJourneys() {
  const [journeys, setJourneys] = useState<UserJourney[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchJourneys = async () => {
    setLoading(true);
    setError(null);
    const { data, error: err } = await supabase
      .from('user_journeys')
      .select('*')
      .order('users', { ascending: false });

    if (err) {
      setError(err.message);
      setJourneys([]);
    } else {
      setJourneys((data ?? []) as UserJourney[]);
    }
    setLoading(false);
  };

  useEffect(() => {
    fetchJourneys();
  }, []);

  const metrics: UserJourneyMetrics = useMemo(() => {
    if (!journeys.length) {
      return { totalPaths: 0, totalUsers: 0, avgConversion: 0, avgDurationLabel: '0s' };
    }
    const totalUsers = journeys.reduce((s, p) => s + (p.users ?? 0), 0);
    const avgConversion =
      journeys.reduce((s, p) => s + Number(p.conversion_rate ?? 0), 0) / journeys.length;
    const avgDurationSec =
      journeys.reduce((s, p) => s + (p.avg_duration_seconds ?? 0), 0) / journeys.length;
    return {
      totalPaths: journeys.length,
      totalUsers,
      avgConversion: Math.round(avgConversion * 10) / 10,
      avgDurationLabel: formatDuration(avgDurationSec),
    };
  }, [journeys]);

  return { journeys, metrics, loading, error, refetch: fetchJourneys, formatDuration };
}
