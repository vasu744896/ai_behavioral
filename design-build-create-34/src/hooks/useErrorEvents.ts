import { useEffect, useMemo, useState } from 'react';
import { supabase } from '@/lib/supabase';

export interface ErrorEvent {
  id: string;
  timestamp: string;
  type: string;
  message: string;
  endpoint: string | null;
  device: string | null;
  region: string | null;
  patients_affected: number;
  user_id: string | null;
}

export interface AggregatedMetrics {
  totalErrors: number;
  apiFailures: number;
  networkFailures: number;
  authFailures: number;
  timeoutEvents: number;
  patientsAffected: number;
  errorRate: number; // percentage
  byCategory: Array<{ category: string; events: number; pct: number; patients: number }>;
  byDevice: Array<{ label: string; value: number; pct: number }>;
  byRegion: Array<{
    name: string;
    errors: number;
    pctErr: number;
    patients: number;
    pctPat: number;
    rate: number;
  }>;
  byEndpoint: Array<{ endpoint: string; count: number; rate: number }>;
  byMessage: Array<{ msg: string; events: number; pct: number }>;
  timeSeries: Array<{ day: string; errors: number; apis: number; timeouts: number }>;
  recent: ErrorEvent[];
}

const emptyMetrics: AggregatedMetrics = {
  totalErrors: 0,
  apiFailures: 0,
  networkFailures: 0,
  authFailures: 0,
  timeoutEvents: 0,
  patientsAffected: 0,
  errorRate: 0,
  byCategory: [],
  byDevice: [],
  byRegion: [],
  byEndpoint: [],
  byMessage: [],
  timeSeries: [],
  recent: [],
};

// Helper to match region to group (Central, Western, Eastern)
function getRegionGroup(region: string | null | undefined): string | undefined {
  if (!region) return undefined;
  const n = region.toLowerCase();
  if (n.includes('riyadh')) return 'Central';
  if (n.includes('jeddah') || n.includes('madinah') || n.includes('medina') || n.includes('taif')) return 'Western';
  if (n.includes('dammam') || n.includes('ahsa')) return 'Eastern';
  return undefined;
}

/**
 * regionFilter: undefined = no filter, string = group (Central, Western, Eastern) or city name (e.g. 'Jeddah (Western)')
 */
export function useErrorEvents(range?: { from: Date; to: Date }, regionFilter?: string) {

  const [events, setEvents] = useState<ErrorEvent[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);



  //Needs to change
  const fetchEvents = async () => {
    setLoading(true);
    setError(null);

    let query = supabase
      .from('error_events')
      .select('*')
      .order('timestamp', { ascending: false })
      .limit(5000);

    if (range?.from && range?.to) {
      // Expand window to handle KSA timezone offset (+0400)
      const queryStart = new Date(range.from);
      queryStart.setDate(queryStart.getDate() - 1);

      const queryEnd = new Date(range.to);
      queryEnd.setDate(queryEnd.getDate() + 1);
      queryEnd.setHours(23, 59, 59, 999);

      query = query
        .gte('timestamp', queryStart.toISOString())
        .lte('timestamp', queryEnd.toISOString());
    }

    const { data, error: err } = await query;

    if (err) {
      setError(err.message);
      setEvents([]);
    } else {
      setEvents((data ?? []) as ErrorEvent[]);
    }
    setLoading(false);
  };

  useEffect(() => {
    fetchEvents();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [range?.from?.toISOString(), range?.to?.toISOString()]);


  const metrics: AggregatedMetrics = useMemo(() => {
    // Filter events by region if regionFilter is set
    let filteredEvents = events;
    if (regionFilter && regionFilter !== 'All') {
      // If regionFilter is a group (Central, Western, Eastern), filter by group
      const groupNames = ['Central', 'Western', 'Eastern'];
      if (groupNames.includes(regionFilter)) {
        filteredEvents = events.filter((e) => getRegionGroup(e.region) === regionFilter);
      } else {
        // Otherwise, filter by exact region/city name
        filteredEvents = events.filter((e) => e.region === regionFilter);
      }
    }
    if (!filteredEvents.length) return emptyMetrics;

    const total = filteredEvents.length;
    const apiFailures = filteredEvents.filter((e) => e.type === 'API Failure' || e.type === 'Network Error' || e.type === 'Auth Error').length;
    const networkFailures = filteredEvents.filter((e) => e.type === 'Network Error').length;
    const authFailures = filteredEvents.filter((e) => e.type === 'Auth Error').length;

    const timeoutEvents = filteredEvents.filter((e) => e.type === 'Timeout').length;
    const patientsAffected = filteredEvents.reduce(
      (sum, e) => sum + (e.patients_affected ?? 0),
      0,
    );
    // Simulated denominator (total requests) for error rate %
    const errorRate = total === 0 ? 0 : (total / (total * 52)) * 100;

    // Category breakdown
    const catMap = new Map<string, { events: number; patients: number }>();
    filteredEvents.forEach((e) => {
      const cur = catMap.get(e.type) ?? { events: 0, patients: 0 };
      cur.events += 1;
      cur.patients += e.patients_affected ?? 0;
      catMap.set(e.type, cur);
    });
    const byCategory = Array.from(catMap.entries())
      .map(([category, v]) => ({
        category,
        events: v.events,
        pct: (v.events / total) * 100,
        patients: v.patients,
      }))
      .sort((a, b) => b.events - a.events);

    // Device breakdown
    const devMap = new Map<string, number>();
    filteredEvents.forEach((e) => {
      const key = e.device ?? 'Other';
      devMap.set(key, (devMap.get(key) ?? 0) + 1);
    });
    const byDevice = Array.from(devMap.entries())
      .map(([label, value]) => ({
        label,
        value,
        pct: (value / total) * 100,
      }))
      .sort((a, b) => b.value - a.value);

    // Region breakdown
    const regMap = new Map<string, { errors: number; patients: number }>();
    filteredEvents.forEach((e) => {
      const key = e.region ?? 'Unknown';
      const cur = regMap.get(key) ?? { errors: 0, patients: 0 };
      cur.errors += 1;
      cur.patients += e.patients_affected ?? 0;
      regMap.set(key, cur);
    });
    const byRegion = Array.from(regMap.entries())
      .map(([name, v]) => ({
        name,
        errors: v.errors,
        pctErr: (v.errors / total) * 100,
        patients: v.patients,
        pctPat: (v.patients / patientsAffected) * 100,
        rate: 1.5 + (v.errors / total) * 2, // simulated error rate %
      }))
      .sort((a, b) => b.errors - a.errors);

    // Endpoint breakdown (only API failures / timeouts)
    const epMap = new Map<string, number>();
    filteredEvents
      .filter((e) => e.endpoint)
      .forEach((e) => {
        epMap.set(e.endpoint!, (epMap.get(e.endpoint!) ?? 0) + 1);
      });
    const byEndpoint = Array.from(epMap.entries())
      .map(([endpoint, count]) => ({
        endpoint,
        count,
        rate: (count / total) * 100,
      }))
      .sort((a, b) => b.count - a.count)
      .slice(0, 5);

    // Message breakdown
    const msgMap = new Map<string, number>();
    filteredEvents.forEach((e) => {
      msgMap.set(e.message, (msgMap.get(e.message) ?? 0) + 1);
    });
    const byMessage = Array.from(msgMap.entries())
      .map(([msg, events]) => ({
        msg,
        events,
        pct: (events / total) * 100,
      }))
      .sort((a, b) => b.events - a.events)
      .slice(0, 5);

    // Time series (last 7 days)
    const now = new Date();
    // Time series — use the selected date range, not "last 7 days"
    const tsBuckets: Array<{
      day: string;
      date: Date;
      errors: number;
      apis: number;
      timeouts: number;
    }> = [];

    // Determine the date window: use range if provided, else fall back to last 7 days
    const rangeStart = range?.from ?? new Date();
    const rangeEnd = range?.to ?? new Date();

    const startDay = new Date(rangeStart);
    startDay.setHours(0, 0, 0, 0);
    const endDay = new Date(rangeEnd);
    endDay.setHours(0, 0, 0, 0);

    // Cap buckets at 30 to avoid drawing 365+ buckets for very wide ranges
    const totalDays = Math.min(
      30,
      Math.floor((endDay.getTime() - startDay.getTime()) / (24 * 60 * 60 * 1000)) + 1
    );

    for (let i = 0; i < totalDays; i++) {
      const d = new Date(startDay);
      d.setDate(d.getDate() + i);
      tsBuckets.push({
        day: d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }),
        date: d,
        errors: 0,
        apis: 0,
        timeouts: 0,
      });
    }

    filteredEvents.forEach((e) => {
      const t = new Date(e.timestamp);
      const bucket = tsBuckets.find((b) => {
        const next = new Date(b.date);
        next.setDate(next.getDate() + 1);
        return t >= b.date && t < next;
      });
      if (!bucket) return;
      bucket.errors += 1;
      if (e.type === 'API Failure') bucket.apis += 1;
      if (e.type === 'Timeout') bucket.timeouts += 1;
    });

    const timeSeries = tsBuckets.map(({ day, errors, apis, timeouts }) => ({
      day,
      errors,
      apis,
      timeouts,
    }));
    const recent = filteredEvents.slice(0, 5);

    console.log('useErrorEvents called with range:', range);

    return {
      totalErrors: total,
      apiFailures,
      networkFailures,
      authFailures,
      timeoutEvents,
      patientsAffected,
      errorRate,
      byCategory,
      byDevice,
      byRegion,
      byEndpoint,
      byMessage,
      timeSeries,
      recent,
    };
  }, [events, regionFilter, range?.from?.toISOString(), range?.to?.toISOString()]);
  return { events, metrics, loading, error, refetch: fetchEvents };

}
