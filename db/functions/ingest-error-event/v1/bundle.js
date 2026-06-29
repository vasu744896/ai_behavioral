import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const ALLOWED_TYPES = ['API Failure', 'Timeout', 'Validation Error', 'Auth Error', 'Server Error', 'Client Error'];
const ALLOWED_DEVICES = ['iOS App', 'Android App', 'Web (Browser)', 'iPad App', 'Other'];
const ALLOWED_REGIONS = ['Riyadh', 'Jeddah', 'Dammam', 'Madinah'];

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405,
      headers: { 'Content-Type': 'application/json', ...corsHeaders },
    });
  }

  try {
    const body = await req.json().catch(() => ({}));
    const {
      type,
      message,
      endpoint,
      device,
      region,
      patients_affected,
    } = body ?? {};

    if (!type || !message) {
      return new Response(
        JSON.stringify({ error: 'Missing required fields: type and message' }),
        { status: 400, headers: { 'Content-Type': 'application/json', ...corsHeaders } },
      );
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

    if (!supabaseUrl || !serviceKey) {
      return new Response(
        JSON.stringify({ error: 'Server misconfigured: missing Supabase env' }),
        { status: 500, headers: { 'Content-Type': 'application/json', ...corsHeaders } },
      );
    }

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const row = {
      timestamp: new Date().toISOString(),
      type: ALLOWED_TYPES.includes(type) ? type : 'Server Error',
      message: String(message).slice(0, 500),
      endpoint: endpoint ? String(endpoint).slice(0, 200) : null,
      device: ALLOWED_DEVICES.includes(device) ? device : null,
      region: ALLOWED_REGIONS.includes(region) ? region : null,
      patients_affected: Number.isFinite(Number(patients_affected))
        ? Math.max(0, Math.floor(Number(patients_affected)))
        : 0,
      user_id: null,
    };

    const { data, error } = await admin
      .from('error_events')
      .insert(row)
      .select()
      .single();

    if (error) {
      return new Response(JSON.stringify({ error: error.message }), {
        status: 500,
        headers: { 'Content-Type': 'application/json', ...corsHeaders },
      });
    }

    return new Response(JSON.stringify({ success: true, event: data }), {
      status: 200,
      headers: { 'Content-Type': 'application/json', ...corsHeaders },
    });
  } catch (err) {
    return new Response(
      JSON.stringify({ error: err instanceof Error ? err.message : 'Unknown error' }),
      { status: 500, headers: { 'Content-Type': 'application/json', ...corsHeaders } },
    );
  }
});
