import { createClient } from '@supabase/supabase-js';

const url = import.meta.env.VITE_SUPABASE_URL;
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;
const configured = url && key && !url.includes('YOUR_PROJECT_REF') && !key.includes('YOUR_KEY');
export const supabase = configured ? createClient(url, key) : null;
