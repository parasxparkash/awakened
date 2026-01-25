import { redirect } from '@sveltejs/kit';
import { createClient } from '@supabase/supabase-js';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ cookies, url }) => {
  // Get Supabase client
  const supabase = createClient(
    import.meta.env.VITE_SUPABASE_URL,
    import.meta.env.VITE_SUPABASE_ANON_KEY,
    {
      cookies: {
        get(name: string) {
          return cookies.get(name);
        },
        set(name: string, value: string, options: any) {
          cookies.set(name, value, options);
        },
        remove(name: string, options: any) {
          cookies.delete(name, options);
        }
      }
    }
  );

  // Get session from cookies
  const { data: { session }, error: sessionError } = await supabase.auth.getSession();

  if (sessionError || !session) {
    throw redirect(302, '/auth?redirect=' + encodeURIComponent(url.pathname));
  }

  // Check if user is moderator (server-side check)
  const { data: user, error: userError } = await supabase
    .from('users')
    .select('is_moderator, is_banned')
    .eq('id', session.user.id)
    .single();

  if (userError || !user) {
    throw redirect(302, '/');
  }

  if (!user.is_moderator) {
    throw redirect(302, '/');
  }

  if (user.is_banned) {
    throw redirect(302, '/');
  }

  return {
    session,
    isModerator: true
  };
};
