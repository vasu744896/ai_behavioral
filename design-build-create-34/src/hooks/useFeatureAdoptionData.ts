import { useEffect, useMemo, useState } from 'react';
import { supabase } from '@/lib/supabase';

export interface FeatureAdoptionScreen {
  id: number;
  screen_name: string;
  users_affected: number;     // ← matches your table
  dropoff_pct: number;        // ← matches your table
  reason: string | null;
  severity: 'high' | 'medium' | 'low';
}

export interface FeatureAdoptionMetrics {
  totalUsersAffected: number;
  highImpactScreens: number;
  topScreen: { screen: string; pct: number } | null;
}

export function useFeatureAdoptionData() {
  const [screens, setScreens] = useState<FeatureAdoptionScreen[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchAll = async () => {
    setLoading(true);
    setError(null);

    const { data, error: err } = await supabase
      .from('feature_adoption_screens')
      .select('*')
      .order('id', { ascending: true });

    if (err) {
      setError(err.message);
      setScreens([]);
    } else {
      setScreens((data ?? []) as FeatureAdoptionScreen[]);
    }
    setLoading(false);
  };

  useEffect(() => {
    fetchAll();
  }, []);

  const metrics: FeatureAdoptionMetrics = useMemo(() => {
    if (!screens.length) {
      return { totalUsersAffected: 0, highImpactScreens: 0, topScreen: null };
    }

    const totalUsersAffected = screens.reduce(
      (sum, s) => sum + (s.users_affected ?? 0),
      0
    );

    let topScreen: FeatureAdoptionMetrics['topScreen'] = null;
    for (const s of screens) {
      const pct = Number(s.dropoff_pct ?? 0);
      if (!topScreen || pct > topScreen.pct) {
        topScreen = { screen: s.screen_name, pct };
      }
    }

    return {
      totalUsersAffected,
      highImpactScreens: 0, // can't compute without an impact column
      topScreen,
    };
  }, [screens]);

  return { screens, metrics, loading, error, refetch: fetchAll };
}