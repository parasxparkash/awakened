<script>
  import { goto } from '$app/navigation';
  import { supabase } from '$lib/supabase';
  import { isAuthenticated, currentUser, isModerator } from '$lib/stores';
  import PostList from '$components/PostList.svelte';
  import PostComposer from '$components/PostComposer.svelte';

  export let params;
  let posts = [];
  let thread;
  let board;
  let deletingThread = false;
  let isBoardMod = false;

  // initial load
  const loadPosts = async () => {
    // Load thread and board data in parallel
    const [threadResult, postsResult] = await Promise.all([
      supabase
        .from('threads')
        .select('*, boards(*)')
        .eq('id', params.id)
        .single(),
      supabase.rpc('get_thread_posts_with_usernames', { p_thread_id: params.id })
    ]);
    
    const threadData = threadResult.data;
    thread = threadData;
    board = threadData?.boards;

    if (board?.id) {
      const { data: modCheck } = await supabase.rpc('is_board_moderator', { board_uuid: board.id });
      isBoardMod = !!modCheck;
    }

    // Use optimized RPC function that returns posts with usernames
    posts = postsResult.data || [];
  };

  loadPosts();

  // realtime - handle both new posts and replies
  supabase
    .channel('posts')
    .on(
      'postgres_changes',
      { event: 'INSERT', table: 'posts', filter: `thread_id=eq.${params.id}` },
      async payload => {
        // Fetch username efficiently (could be cached in a Map for better performance)
        let username = null;
        if (payload.new.user_id) {
          // Try to get from existing posts first (cache)
          const existingPost = posts.find(p => p.user_id === payload.new.user_id);
          if (existingPost?.username) {
            username = existingPost.username;
          } else {
            const { data: userData } = await supabase
              .from('users')
              .select('username')
              .eq('id', payload.new.user_id)
              .single();
            username = userData?.username;
          }
        }
        
        // Add new post to the flat list (PostList will build the tree)
        posts = [...posts, { ...payload.new, username }];
        
        // Update parent's reply_count locally if this is a reply
        if (payload.new.parent_post_id) {
          const parentIdx = posts.findIndex(p => p.id === payload.new.parent_post_id);
          if (parentIdx !== -1) {
            posts[parentIdx].reply_count = (posts[parentIdx].reply_count || 0) + 1;
            posts = posts;
          }
        }
      }
    )
    .on(
      'postgres_changes',
      { event: 'UPDATE', table: 'posts', filter: `thread_id=eq.${params.id}` },
      payload => {
        // Update existing post in place
        const idx = posts.findIndex(p => p.id === payload.new.id);
        if (idx !== -1) {
          posts[idx] = { ...posts[idx], ...payload.new };
          posts = posts;
        }
      }
    )
    .on(
      'postgres_changes',
      { event: 'DELETE', table: 'posts', filter: `thread_id=eq.${params.id}` },
      payload => {
        // Remove deleted post from local array
        posts = posts.filter(p => p.id !== payload.old.id);
      }
    )
    .subscribe();

  function canDeleteThread() {
    if (!$isAuthenticated || !$currentUser || !thread) return false;
    return thread.user_id === $currentUser.id || $isModerator || isBoardMod;
  }

  async function deleteThread() {
    if (!canDeleteThread()) return;
    
    const confirmed = confirm('Are you sure you want to delete this thread? All posts will be deleted. This action cannot be undone.');
    if (!confirmed) return;
    
    deletingThread = true;
    
    try {
      const useRpc = isBoardMod && thread.user_id !== $currentUser.id && !$isModerator;
      if (useRpc) {
        const { error } = await supabase.rpc('delete_thread_as_mod', { p_thread_id: thread.id });
        if (error) throw error;
      } else {
        const { error } = await supabase.from('threads').delete().eq('id', thread.id);
        if (error) throw error;
      }
      goto(`/b/${board?.slug || ''}`);
    } catch (err) {
      console.error('Failed to delete thread:', err);
      alert('Failed to delete thread. Please try again.');
    } finally {
      deletingThread = false;
    }
  }
</script>

<div class="thread-page">
  {#if thread}
    <div class="thread-header">
      <div class="header-top">
        <a href={`/b/${board?.slug}`} class="back-link">← /{board?.slug}/</a>
        {#if canDeleteThread()}
          <button 
            class="delete-thread-btn"
            on:click={deleteThread}
            disabled={deletingThread}
            title="Delete thread"
          >
            <svg class="delete-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <polyline points="3 6 5 6 21 6"></polyline>
              <path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"></path>
              <line x1="10" y1="11" x2="10" y2="17"></line>
              <line x1="14" y1="11" x2="14" y2="17"></line>
            </svg>
            {deletingThread ? 'Deleting...' : 'Delete'}
          </button>
        {/if}
      </div>
      <h1>{thread.title}</h1>
      {#if thread.pinned}
        <span class="pin-badge">Pinned</span>
      {/if}
    </div>
  {/if}

  <PostList {posts} threadId={params.id} isSensitive={board?.is_sensitive} boardId={board?.id} isBoardMod={isBoardMod} />
  <PostComposer threadId={params.id} isSensitive={board?.is_sensitive} />
</div>

<style>
  .thread-page {
    min-height: 100%;
  }

  .thread-header {
    padding: 20px;
    border-bottom: 1px solid var(--border-color);
  }

  .header-top {
    display: flex;
    justify-content: space-between;
    align-items: center;
    margin-bottom: 8px;
  }

  .delete-thread-btn {
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 6px 12px;
    background: none;
    border: 1px solid var(--border-color);
    border-radius: 4px;
    color: var(--text-secondary);
    font-size: 13px;
    cursor: pointer;
    transition: all 0.2s;
  }

  .delete-thread-btn:hover:not(:disabled) {
    color: #ef4444;
    border-color: #ef4444;
    background: rgba(239, 68, 68, 0.1);
  }

  .delete-thread-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .delete-icon {
    width: 14px;
    height: 14px;
    flex-shrink: 0;
  }

  .back-link {
    display: inline-block;
    color: var(--accent-color);
    font-size: 14px;
    margin-bottom: 8px;
  }

  .back-link:hover {
    text-decoration: none;
    opacity: 0.8;
  }

  .thread-header h1 {
    font-size: 22px;
    font-weight: 700;
    color: var(--text-primary);
    margin-bottom: 8px;
  }

  .pin-badge {
    display: inline-block;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 2px 8px;
    border-radius: 4px;
    font-size: 11px;
    font-weight: 600;
    text-transform: uppercase;
  }

  /* Responsive */
  @media (max-width: 768px) {
    .thread-header {
      padding: 16px;
    }

    .header-top {
      margin-bottom: 6px;
    }

    .back-link {
      font-size: 13px;
    }

    .delete-thread-btn {
      padding: 4px 10px;
      font-size: 12px;
    }

    .delete-icon {
      width: 12px;
      height: 12px;
    }

    .thread-header h1 {
      font-size: 18px;
      margin-bottom: 6px;
    }

    .pin-badge {
      font-size: 10px;
      padding: 2px 6px;
    }
  }

  @media (max-width: 480px) {
    .thread-header {
      padding: 12px;
    }

    .delete-thread-btn {
      padding: 4px 8px;
      font-size: 11px;
    }

    .thread-header h1 {
      font-size: 16px;
    }
  }
</style>