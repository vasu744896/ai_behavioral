import React, { useMemo } from 'react';
import { MapContainer, TileLayer, CircleMarker, Tooltip } from 'react-leaflet';
import { Info } from 'lucide-react';
import { AggregatedMetrics } from '@/hooks/useErrorEvents';
import 'leaflet/dist/leaflet.css';

// Coordinates for the city/area each region label represents
const KSA_REGION_COORDS: Record<string, { lat: number; lng: number; short: string; group: string }> = {
  'Riyadh (Central)':                 { lat: 24.7136, lng: 46.6753, short: 'Riyadh', group: 'Central' },
  'Jeddah (Western)':                 { lat: 21.4858, lng: 39.1925, short: 'Jeddah', group: 'Western' },
  'Madinah (Western / North-West)':   { lat: 24.5247, lng: 39.5692, short: 'Madinah', group: 'Western' },
  'Dammam / Al-Ahsa (Eastern)':       { lat: 26.4207, lng: 50.0888, short: 'Dammam', group: 'Eastern' },
};

// Robust matcher — handles minor wording variations from the DB
const matchRegion = (raw: string) => {
  const n = raw.toLowerCase();
  if (n.includes('riyadh')) return 'Riyadh (Central)';
  if (n.includes('jeddah')) return 'Jeddah (Western)';
  if (n.includes('madinah') || n.includes('medina')) return 'Madinah (Western / North-West)';
  if (n.includes('dammam') || n.includes('ahsa')) return 'Dammam / Al-Ahsa (Eastern)';
  return undefined;
};

interface Props {
  regions: AggregatedMetrics['byRegion'];
}

const RegionMap: React.FC<Props> = ({ regions }) => {

  // Individual city points (only those we know coordinates for)
  const cityPoints = useMemo(() => {
    return regions
      .map((r) => {
        const key = matchRegion(r.name);
        if (!key || !KSA_REGION_COORDS[key]) return null;
        return {
          key: `${key}-${r.name}`,
          ...KSA_REGION_COORDS[key],
          errors: r.errors,
          patients: r.patients,
          label: r.name,
        };
      })
      .filter(Boolean) as Array<{
        key: string;
        lat: number;
        lng: number;
        short: string;
        group: string;
        errors: number;
        patients: number;
        label: string;
      }>;
  }, [regions]);

  // Grouped region points (Western, Central, Eastern)
  const regionGroups = useMemo(() => {
    // Map group name to { errors, patients, lat, lng, short }
    const groupMeta: Record<string, { lat: number; lng: number; short: string }> = {
      Central: { lat: 24.7136, lng: 46.6753, short: 'Central' },
      Western: { lat: 21.4858, lng: 39.1925, short: 'Western' },
      Eastern: { lat: 26.4207, lng: 50.0888, short: 'Eastern' },
    };
    const acc: Record<string, { errors: number; patients: number }> = {
      Central: { errors: 0, patients: 0 },
      Western: { errors: 0, patients: 0 },
      Eastern: { errors: 0, patients: 0 },
    };
    regions.forEach((r) => {
      const key = matchRegion(r.name);
      if (!key || !KSA_REGION_COORDS[key]) return;
      const group = KSA_REGION_COORDS[key].group;
      acc[group].errors += r.errors;
      acc[group].patients += r.patients;
    });
    return Object.entries(acc).map(([group, v]) => ({
      group,
      ...groupMeta[group],
      errors: v.errors,
      patients: v.patients,
    }));
  }, [regions]);

  // For scaling, use both city and region group errors
  const maxErrors = Math.max(
    1,
    ...cityPoints.map((p) => p.errors),
    ...regionGroups.map((g) => g.errors)
  );

  // Scale circle radius by errors (linear, capped)
  const radiusFor = (errors: number, isRegion = false) =>
    (isRegion ? 22 : 12) + (errors / maxErrors) * (isRegion ? 38 : 18);

  // Color ramp — orange → red as errors approach the max
  const colorFor = (errors: number) => {
    const ratio = errors / maxErrors;
    if (ratio > 0.75) return '#dc2626'; // red-600
    if (ratio > 0.5)  return '#ea580c'; // orange-600
    return '#f97316';                    // orange-500
  };

  return (
    <div className="bg-white border border-slate-200 rounded-xl p-4">
      <div className="flex items-center gap-1.5 mb-3">
        <h3 className="text-sm font-semibold text-slate-900">
          Errors & Patients by Region (KSA)
        </h3>
        <Info size={12} className="text-slate-400" />
      </div>

      <div className="rounded-lg overflow-hidden border border-slate-200">
        <MapContainer
          center={[24.5, 45.0]}     // roughly the geographic center of KSA
          zoom={5}
          style={{ height: 360, width: '100%' }}
          scrollWheelZoom={false}
        >
          <TileLayer
            attribution='&copy; <a href="https://osm.org">OpenStreetMap</a>'
            url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png"
          />

          {/* Individual city markers */}
          {cityPoints.map((p) => (
            <CircleMarker
              key={p.key}
              center={[p.lat, p.lng]}
              radius={radiusFor(p.errors)}
              pathOptions={{
                color: colorFor(p.errors),
                fillColor: colorFor(p.errors),
                fillOpacity: 0.35,
                weight: 1,
              }}
            >
              <Tooltip direction="top" offset={[0, -8]} opacity={1}>
                <div className="text-xs">
                  <div className="font-semibold text-slate-900">{p.label}</div>
                  <div className="text-slate-600">
                    {p.errors.toLocaleString()} errors · {p.patients.toLocaleString()} pts
                  </div>
                </div>
              </Tooltip>
            </CircleMarker>
          ))}

          {/* Highlighted region group markers (on top, larger) */}
          {regionGroups.map((g) => (
            <CircleMarker
              key={g.group}
              center={[g.lat, g.lng]}
              radius={radiusFor(g.errors, true)}
              pathOptions={{
                color: colorFor(g.errors),
                fillColor: colorFor(g.errors),
                fillOpacity: 0.18,
                weight: 3,
              }}
            >
              <Tooltip direction="top" offset={[0, -12]} opacity={1}>
                <div className="text-xs">
                  <div className="font-bold text-slate-900">{g.group} Region</div>
                  <div className="text-slate-600">
                    {g.errors.toLocaleString()} errors · {g.patients.toLocaleString()} pts
                  </div>
                </div>
              </Tooltip>
            </CircleMarker>
          ))}
        </MapContainer>
      </div>

      <div className="mt-3 grid grid-cols-2 sm:grid-cols-4 gap-2 text-xs">
        {/* Region group summary */}
        {regionGroups.map((g) => (
          <div key={g.group} className="flex items-center gap-2 font-bold">
            <span
              className="h-2.5 w-2.5 rounded-full shrink-0"
              style={{ backgroundColor: colorFor(g.errors) }}
            />
            <div className="min-w-0">
              <div className="text-slate-700 truncate">{g.group} Region</div>
              <div className="text-slate-500 tabular-nums">
                {g.errors.toLocaleString()} · {g.patients.toLocaleString()} pts
              </div>
            </div>
          </div>
        ))}
        {/* Individual city summary */}
        {cityPoints
          .sort((a, b) => b.errors - a.errors)
          .map((p) => (
            <div key={p.key} className="flex items-center gap-2">
              <span
                className="h-2 w-2 rounded-full shrink-0"
                style={{ backgroundColor: colorFor(p.errors) }}
              />
              <div className="min-w-0">
                <div className="text-slate-700 truncate">{p.label}</div>
                <div className="text-slate-500 tabular-nums">
                  {p.errors.toLocaleString()} · {p.patients.toLocaleString()} pts
                </div>
              </div>
            </div>
          ))}
      </div>
    </div>
  );
};

export default RegionMap;