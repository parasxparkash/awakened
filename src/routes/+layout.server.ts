import { createClient } from '@supabase/supabase-js';

const supabase = createClient(import.meta.env.VITE_SUPABASE_URL, import.meta.env.VITE_SUPABASE_ANON_KEY);

export async function load({}) {
  // Fetch top 10 communities (boards) with member count
  const { data: boards } = await supabase
    .from('boards')
    .select('*, member_count')
    .order('member_count', { ascending: false })
    .limit(10);

  // Fetch trending tags - ordered by usage count
  const { data: tags } = await supabase
    .from('tags')
    .select('*')
    .order('usage_count', { ascending: false })
    .limit(10);

  return { 
    boards: boards || [],
    tags: tags || []
  };
}