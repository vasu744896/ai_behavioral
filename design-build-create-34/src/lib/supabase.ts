import { PostgrestClient } from '@supabase/postgrest-js';

const POSTGREST_URL = import.meta.env.VITE_POSTGREST_URL ?? 'http://localhost:3001';

const supabase = new PostgrestClient(POSTGREST_URL, {
  fetch: (input, init) => {
    const token = localStorage.getItem('token');
    return fetch(input, {
      ...init,
      headers: {
        ...init?.headers,
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
    });
  },
});

export { supabase };