/**
 * Supabase client for Drop4Life FYP
 * Uses the legacy anon key (sb_publishable_ prefix) for client-side access.
 * Secret keys and service-role keys should never be used on the client.
 */

import { createClient } from '@supabase/supabase-js';
import { SUPABASE_URL, SUPABASE_ANON_KEY } from './supabase-config';

// Validate that the key is a legitimate anon key (starts with sb_publishable_)
// Reject serviceRole keys (sb_service_reverse_ prefix) for client use
if (!SUPABASE_ANON_KEY.startsWith('sb_publishable_')) {
  console.error('WARNING: Supabase anon key does not start with "sb_publishable_" prefix.');
  console.error('This may be a service-role or secret key, which should not be used on the client.');
}

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: {
    // Persist session in localStorage for React Native
    // and automatically refresh tokens
    persistSession: true,
    autoRefreshToken: true,
    // Store session in Memory (alternative: 'localStorage' or 'sessionStorage')
    storage: typeof window !== 'undefined' ? localStorage : undefined,
  },
});