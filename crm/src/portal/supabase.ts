import { createClient, type SupabaseClient } from '@supabase/supabase-js';

const url = import.meta.env.VITE_SUPABASE_URL;
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;

/** Null until the project's Supabase values are set at build time. */
export const supabase: SupabaseClient | null = url && key ? createClient(url, key) : null;
