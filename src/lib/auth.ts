// Authentication Store and Functions - Using Supabase Auth
import { writable, derived, get } from 'svelte/store';
import { supabase } from './supabase';
import type { User as SupabaseUser, Session } from '@supabase/supabase-js';

// Types
export interface User {
  id: string;
  username: string;
  email: string;
  anon_hash: string;
  is_moderator: boolean;
  is_banned: boolean;
  ban_reason?: string;
  post_count: number;
  created_at: string;
}

export interface AuthState {
  user: User | null;
  session: Session | null;
  loading: boolean;
  error: string | null;
}

// Constants
export const POST_LIMIT = 5; // Maximum posts per day
export const MAX_CONTENT_LENGTH = 10000; // Maximum post content length

// ============================================
// VALIDATION UTILITIES
// ============================================

// Email validation regex (RFC 5322 compliant)
const EMAIL_REGEX = /^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$/;

/**
 * Validate email address format
 */
export function isValidEmail(email: string): boolean {
  if (!email || email.length > 254) return false;
  return EMAIL_REGEX.test(email);
}

/**
 * Password strength requirements:
 * - Minimum 8 characters
 * - At least one uppercase letter
 * - At least one lowercase letter
 * - At least one number
 * - At least one special character
 */
export interface PasswordValidation {
  isValid: boolean;
  errors: string[];
}

export function validatePassword(password: string): PasswordValidation {
  const errors: string[] = [];
  
  if (!password || password.length < 8) {
    errors.push('Password must be at least 8 characters');
  }
  if (password.length > 128) {
    errors.push('Password must be less than 128 characters');
  }
  if (!/[A-Z]/.test(password)) {
    errors.push('Password must contain at least one uppercase letter');
  }
  if (!/[a-z]/.test(password)) {
    errors.push('Password must contain at least one lowercase letter');
  }
  if (!/[0-9]/.test(password)) {
    errors.push('Password must contain at least one number');
  }
  if (!/[!@#$%^&*()_+\-=\[\]{};':"\\|,.<>\/?]/.test(password)) {
    errors.push('Password must contain at least one special character (!@#$%^&*()_+-=[]{};\':"|,.<>/?)');
  }
  
  return {
    isValid: errors.length === 0,
    errors
  };
}

/**
 * Validate username format
 */
export function validateUsername(username: string): { isValid: boolean; error?: string } {
  if (!username) {
    return { isValid: false, error: 'Username is required' };
  }
  if (username.length < 3) {
    return { isValid: false, error: 'Username must be at least 3 characters' };
  }
  if (username.length > 20) {
    return { isValid: false, error: 'Username must be 20 characters or less' };
  }
  if (!/^[a-zA-Z0-9_]+$/.test(username)) {
    return { isValid: false, error: 'Username can only contain letters, numbers, and underscores' };
  }
  if (/^[0-9]/.test(username)) {
    return { isValid: false, error: 'Username cannot start with a number' };
  }
  
  // Check for reserved/banned usernames
  const reservedUsernames = ['admin', 'moderator', 'mod', 'system', 'support', 'help', 'root', 'null', 'undefined'];
  if (reservedUsernames.includes(username.toLowerCase())) {
    return { isValid: false, error: 'This username is reserved' };
  }
  
  return { isValid: true };
}

// Helper to generate anon hash
async function generateAnonHash(input: string): Promise<string> {
  const encoder = new TextEncoder();
  // Only use input (user ID) to ensure deterministic hash per user
  const data = encoder.encode(input);
  const hash = await crypto.subtle.digest('SHA-256', data);
  return Array.from(new Uint8Array(hash), byte => 
    byte.toString(16).padStart(2, '0')
  ).join('').slice(0, 8);
}

// Fetch or create user profile from users table
async function fetchUserProfile(supabaseUser: SupabaseUser): Promise<User | null> {
  try {
    // Try to get existing profile
    const { data: profile, error } = await supabase
      .from('users')
      .select('*')
      .eq('id', supabaseUser.id)
      .maybeSingle();

    if (profile) {
      return profile as User;
    }

    // Profile doesn't exist, create one
    const username = supabaseUser.user_metadata?.username || 
                     supabaseUser.email?.split('@')[0] || 
                     `user_${supabaseUser.id.slice(0, 8)}`;
    
    const anonHash = await generateAnonHash(supabaseUser.id);

    // Use upsert to handle race conditions
    const { data: newProfile, error: upsertError } = await supabase
      .from('users')
      .upsert({
        id: supabaseUser.id,
        username: username.toLowerCase().replace(/[^a-z0-9_]/g, '_'),
        email: supabaseUser.email,
        anon_hash: anonHash,
        is_moderator: false,
        is_banned: false,
        post_count: 0
      }, {
        onConflict: 'id'
      })
      .select()
      .single();

    if (upsertError) {
      console.error('Error creating user profile:', upsertError);
      
      // If upsert failed, try to fetch again (profile might exist with different username)
      const { data: existingProfile } = await supabase
        .from('users')
        .select('*')
        .eq('id', supabaseUser.id)
        .maybeSingle();
      
      if (existingProfile) {
        return existingProfile as User;
      }
      
      return null;
    }

    return newProfile as User;
  } catch (err) {
    console.error('Error in fetchUserProfile:', err);
    return null;
  }
}

// Create auth store
function createAuthStore() {
  const { subscribe, set, update } = writable<AuthState>({
    user: null,
    session: null,
    loading: true,
    error: null
  });

  return {
    subscribe,
    
    // Initialize auth from Supabase session
    init: async () => {
      update(state => ({ ...state, loading: true }));
      
      try {
        // Get current session
        const { data: { session }, error: sessionError } = await supabase.auth.getSession();
        
        if (sessionError) throw sessionError;
        
        if (session?.user) {
          const profile = await fetchUserProfile(session.user);
          
          if (profile?.is_banned) {
            await supabase.auth.signOut();
            set({ 
              user: null, 
              session: null, 
              loading: false, 
              error: 'Your account has been banned: ' + (profile.ban_reason || 'Violation of community guidelines') 
            });
            return;
          }
          
          set({ user: profile, session, loading: false, error: null });
        } else {
          set({ user: null, session: null, loading: false, error: null });
        }

        // Listen for auth changes
        supabase.auth.onAuthStateChange(async (event, session) => {
          if (event === 'SIGNED_IN' && session?.user) {
            const profile = await fetchUserProfile(session.user);
            
            if (profile?.is_banned) {
              await supabase.auth.signOut();
              set({ 
                user: null, 
                session: null, 
                loading: false, 
                error: 'Your account has been banned: ' + (profile.ban_reason || 'Violation of community guidelines') 
              });
              return;
            }
            
            set({ user: profile, session, loading: false, error: null });
          } else if (event === 'SIGNED_OUT') {
            set({ user: null, session: null, loading: false, error: null });
          } else if (event === 'TOKEN_REFRESHED' && session) {
            update(state => ({ ...state, session }));
          }
        });
        
      } catch (err) {
        console.error('Auth init error:', err);
        set({ user: null, session: null, loading: false, error: null });
      }
    },

    // Sign up with email and password
    signup: async (email: string, password: string, username?: string): Promise<{ success: boolean; error?: string }> => {
      update(state => ({ ...state, loading: true, error: null }));
      
      try {
        // Validate email with proper regex
        if (!isValidEmail(email)) {
          throw new Error('Please enter a valid email address');
        }
        
        // Validate password with complexity requirements
        const passwordValidation = validatePassword(password);
        if (!passwordValidation.isValid) {
          throw new Error(passwordValidation.errors[0]);
        }

        // Validate username if provided
        if (username) {
          const usernameValidation = validateUsername(username);
          if (!usernameValidation.isValid) {
            throw new Error(usernameValidation.error);
          }

          // Check if username exists
          const { data: existing } = await supabase
            .from('users')
            .select('id')
            .eq('username', username.toLowerCase())
            .single();
          
          if (existing) {
            throw new Error('Username already taken');
          }
        }

        // Sign up with Supabase Auth
        const { data, error } = await supabase.auth.signUp({
          email,
          password,
          options: {
            data: {
              username: username?.toLowerCase()
            }
          }
        });

        if (error) throw error;

        if (data.user && !data.session) {
          // Email confirmation required
          update(state => ({ ...state, loading: false }));
          return { success: true, error: 'Please check your email to confirm your account' };
        }

        if (data.user && data.session) {
          const profile = await fetchUserProfile(data.user);
          set({ user: profile, session: data.session, loading: false, error: null });
        }

        return { success: true };
        
      } catch (err: any) {
        const errorMessage = err.message || 'An error occurred during signup';
        update(state => ({ ...state, loading: false, error: errorMessage }));
        return { success: false, error: errorMessage };
      }
    },

    // Login with email and password
    login: async (email: string, password: string): Promise<{ success: boolean; error?: string }> => {
      update(state => ({ ...state, loading: true, error: null }));
      
      try {
        const { data, error } = await supabase.auth.signInWithPassword({
          email,
          password
        });

        if (error) throw error;

        if (data.user && data.session) {
          const profile = await fetchUserProfile(data.user);
          
          if (profile?.is_banned) {
            await supabase.auth.signOut();
            throw new Error('Your account has been banned: ' + (profile.ban_reason || 'Violation of community guidelines'));
          }

          // Update last login
          await supabase
            .from('users')
            .update({ last_login: new Date().toISOString() })
            .eq('id', data.user.id);

          set({ user: profile, session: data.session, loading: false, error: null });
        }

        return { success: true };
        
      } catch (err: any) {
        const errorMessage = err.message || 'Invalid email or password';
        update(state => ({ ...state, loading: false, error: errorMessage }));
        return { success: false, error: errorMessage };
      }
    },

    // Logout
    logout: async () => {
      await supabase.auth.signOut();
      set({ user: null, session: null, loading: false, error: null });
    },

    // Clear error
    clearError: () => {
      update(state => ({ ...state, error: null }));
    },

    // Refresh user data
    refresh: async () => {
      const state = get(auth);
      if (!state.user) return;

      const { data: user } = await supabase
        .from('users')
        .select('*')
        .eq('id', state.user.id)
        .single();

      if (user) {
        update(state => ({ ...state, user }));
      }
    },

    // Password reset
    resetPassword: async (email: string): Promise<{ success: boolean; error?: string }> => {
      try {
        const { error } = await supabase.auth.resetPasswordForEmail(email, {
          redirectTo: `${window.location.origin}/auth/reset-password`
        });
        
        if (error) throw error;
        
        return { success: true };
      } catch (err: any) {
        return { success: false, error: err.message };
      }
    },

    // Update password
    updatePassword: async (newPassword: string): Promise<{ success: boolean; error?: string }> => {
      try {
        // Validate new password with complexity requirements
        const passwordValidation = validatePassword(newPassword);
        if (!passwordValidation.isValid) {
          return { success: false, error: passwordValidation.errors[0] };
        }
        
        const { error } = await supabase.auth.updateUser({
          password: newPassword
        });
        
        if (error) throw error;
        
        return { success: true };
      } catch (err: any) {
        return { success: false, error: err.message };
      }
    }
  };
}

export const auth = createAuthStore();

// Derived stores
export const isAuthenticated = derived(auth, $auth => !!$auth.user && !!$auth.session);
export const isModerator = derived(auth, $auth => $auth.user?.is_moderator ?? false);
export const currentUser = derived(auth, $auth => $auth.user);
export const canPost = derived(auth, $auth => {
  if (!$auth.user) return false;
  if ($auth.user.is_banned) return false;
  return $auth.user.post_count < POST_LIMIT;
});
export const remainingPosts = derived(auth, $auth => {
  if (!$auth.user) return 0;
  return Math.max(0, POST_LIMIT - $auth.user.post_count);
});
