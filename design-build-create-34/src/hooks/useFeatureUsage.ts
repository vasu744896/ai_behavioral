import { useEffect, useMemo, useState, useCallback } from 'react';
import { supabase } from '@/lib/supabase';

export interface FeatureUsageRow {
  id: number;
  group_name: string;
  group_icon: string;
  group_color: string;
  action_name: string;
  users: number;
  percent: number;
  actions_count: number;
  trend_pct: number;
  is_positive_metric: boolean;
  sort_order: number;
  created_at: string;
}

export interface FeatureUsageGroup {
  name: string;
  icon: string;
  color: string;
  rows: FeatureUsageRow[];
}

export interface FeatureUsageMetrics {
  totalActions: number;
  totalUsers: number;
  uniqueFeatures: number;
  avgTrend: number;
}

export interface DateRange {
  from: Date;
  to: Date;
}

export function useFeatureUsage(dateRange?: DateRange) {
  const [rows, setRows] = useState<FeatureUsageRow[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Stable primitives so the effect only re-runs on real range changes,
  // not on every parent render that produces a new Date object.
  const fromIso = dateRange?.from?.toISOString();
  const toIso = dateRange?.to?.toISOString();

  const fetchRows = useCallback(async () => {
    setLoading(true);
    setError(null);

    let query = supabase
      .from('feature_usage')
      .select('*')
      .order('sort_order', { ascending: true });

    if (fromIso) query = query.gte('created_at', fromIso);
    if (toIso) {
      // Make `to` inclusive of the whole day the user picked
      const toEndOfDay = new Date(toIso);
      toEndOfDay.setHours(23, 59, 59, 999);
      query = query.lte('created_at', toEndOfDay.toISOString());
    }

    const { data, error: err } = await query;

    if (err) {
      setError(err.message);
      setRows([]);
    } else {
      setRows((data ?? []) as FeatureUsageRow[]);
    }
    setLoading(false);
  }, [fromIso, toIso]);

  useEffect(() => {
    fetchRows();
  }, [fetchRows]);

  const groups: FeatureUsageGroup[] = useMemo(() => {
    const map = new Map<string, FeatureUsageGroup>();
    rows.forEach((r) => {
      const existing = map.get(r.group_name);
      if (existing) {
        existing.rows.push(r);
      } else {
        map.set(r.group_name, {
          name: r.group_name,
          icon: r.group_icon,
          color: r.group_color,
          rows: [r],
        });
      }
    });
    return Array.from(map.values());
  }, [rows]);

  const metrics: FeatureUsageMetrics = useMemo(() => {
    if (!rows.length) {
      return { totalActions: 0, totalUsers: 0, uniqueFeatures: 0, avgTrend: 0 };
    }
    const totalActions = rows.reduce((s, r) => s + (r.actions_count ?? 0), 0);
    const totalUsers = rows.reduce((s, r) => s + (r.users ?? 0), 0);
    const avgTrend =
      rows.reduce((s, r) => s + Number(r.trend_pct ?? 0), 0) / rows.length;
    return {
      totalActions,
      totalUsers,
      uniqueFeatures: rows.length,
      avgTrend: Math.round(avgTrend * 10) / 10,
    };
  }, [rows]);

  return { rows, groups, metrics, loading, error, refetch: fetchRows };
}