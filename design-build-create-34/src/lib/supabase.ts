import { createClient } from '@supabase/supabase-js';


// Initialize database client
const supabaseUrl = 'https://hxfcawjomupttfsowtyi.databasepad.com';
const supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCIsImtpZCI6IjNiOThlNWU3LTQ2OTEtNDg0ZS05N2M2LWRmNWQ0YTU2ODg4NCJ9.eyJwcm9qZWN0SWQiOiJoeGZjYXdqb211cHR0ZnNvd3R5aSIsInJvbGUiOiJhbm9uIiwiaWF0IjoxNzc3MDA5MzExLCJleHAiOjIwOTIzNjkzMTEsImlzcyI6ImZhbW91cy5kYXRhYmFzZXBhZCIsImF1ZCI6ImZhbW91cy5jbGllbnRzIn0.9je_e-Kgq7WxjLUOYmGCItNKSJF5egFka3GWyujfe3g';
const supabase = createClient(supabaseUrl, supabaseKey);


export { supabase };