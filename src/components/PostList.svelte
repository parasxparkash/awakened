<script>
  import { supabase } from '$lib/supabase';
  import { isAuthenticated, currentUser, isModerator } from '$lib/stores';
  import ReportModal from './ReportModal.svelte';
  import PostComposer from './PostComposer.svelte';
  
  export let posts = [];
  export let threadId = null;
  export let isSensitive = false;
  export let maxDepth = 10;
  
  let userUpvotes = new Set();
  let showReportModal = false;
  let reportingPost = null;
  let replyingToPost = null;
  let collapsedPosts = new Set();
  let deletingPostId = null;

  // Build a tree structure from flat posts array
  $: postTree = buildPostTree(posts);

  function buildPostTree(flatPosts) {
    const postMap = new Map();
    const roots = [];
    
    // First pass: create a map of all posts
    flatPosts.forEach(post => {
      postMap.set(post.id, { ...post, children: [] });
    });
    
    // Second pass: build the tree
    flatPosts.forEach(post => {
      const node = postMap.get(post.id);
      if (post.parent_post_id && postMap.has(post.parent_post_id)) {
        postMap.get(post.parent_post_id).children.push(node);
      } else if (!post.parent_post_id) {
        roots.push(node);
      }
    });
    
    return roots;
  }

  // Load user's upvotes on mount
  $: if ($isAuthenticated && $currentUser) {
    loadUserUpvotes();
  }

  async function loadUserUpvotes() {
    if (!$currentUser) return;
    
    const { data } = await supabase
      .from('upvotes')
      .select('post_id')
      .eq('user_id', $currentUser.id);
    
    if (data) {
      userUpvotes = new Set(data.map(u => u.post_id));
    }
  }

  async function toggleUpvote(post) {
    if (!$isAuthenticated || !$currentUser) return;
    
    const hasUpvoted = userUpvotes.has(post.id);
    
    if (hasUpvoted) {
      // Remove upvote
      await supabase
        .from('upvotes')
        .delete()
        .eq('post_id', post.id)
        .eq('user_id', $currentUser.id);
      
      await supabase.rpc('decrement_upvote', { pid: post.id });
      
      userUpvotes.delete(post.id);
      userUpvotes = userUpvotes; // trigger reactivity
      
      // Update local post count
      const idx = posts.findIndex(p => p.id === post.id);
      if (idx !== -1) {
        posts[idx].upvote_count = Math.max(0, (posts[idx].upvote_count || 0) - 1);
        posts = posts;
      }
    } else {
      // Add upvote
      await supabase
        .from('upvotes')
        .insert({ post_id: post.id, user_id: $currentUser.id });
      
      await supabase.rpc('increment_upvote', { pid: post.id });
      
      userUpvotes.add(post.id);
      userUpvotes = userUpvotes; // trigger reactivity
      
      // Update local post count
      const idx = posts.findIndex(p => p.id === post.id);
      if (idx !== -1) {
        posts[idx].upvote_count = (posts[idx].upvote_count || 0) + 1;
        posts = posts;
      }
    }
  }

  function openReportModal(post) {
    reportingPost = post;
    showReportModal = true;
  }

  function closeReportModal() {
    showReportModal = false;
    reportingPost = null;
  }

  function startReply(post) {
    replyingToPost = post;
  }

  function cancelReply() {
    replyingToPost = null;
  }

  function handleNewReply(event) {
    const { post: newPost } = event.detail;
    // Check if post already exists (may have been added via realtime)
    const exists = posts.some(p => p.id === newPost.id);
    if (!exists) {
      // Add the new reply to posts array
      posts = [...posts, newPost];
    }
    replyingToPost = null;
  }

  function toggleCollapse(postId) {
    if (collapsedPosts.has(postId)) {
      collapsedPosts.delete(postId);
    } else {
      collapsedPosts.add(postId);
    }
    collapsedPosts = collapsedPosts; // trigger reactivity
  }

  function countDescendants(post) {
    let count = post.children?.length || 0;
    post.children?.forEach(child => {
      count += countDescendants(child);
    });
    return count;
  }

  function formatTime(timestamp) {
    if (!timestamp) return 'now';
    const date = new Date(timestamp);
    const now = new Date();
    const diff = Math.floor((now - date) / 1000);
    if (diff < 60) return `${diff}s`;
    if (diff < 3600) return `${Math.floor(diff / 60)}m`;
    if (diff < 86400) return `${Math.floor(diff / 3600)}h`;
    return `${Math.floor(diff / 86400)}d`;
  }

  function canDeletePost(post) {
    if (!$isAuthenticated || !$currentUser) return false;
    // User can delete their own posts or moderators can delete any post
    return post.user_id === $currentUser.id || $isModerator;
  }

  async function deletePost(post) {
    if (!canDeletePost(post)) return;
    
    const confirmed = confirm('Are you sure you want to delete this post? This action cannot be undone.');
    if (!confirmed) return;
    
    deletingPostId = post.id;
    
    try {
      const { error } = await supabase
        .from('posts')
        .delete()
        .eq('id', post.id);
      
      if (error) throw error;
      
      // Remove from local posts array (including nested)
      posts = removePostFromArray(posts, post.id);
    } catch (err) {
      console.error('Failed to delete post:', err);
      alert('Failed to delete post. Please try again.');
    } finally {
      deletingPostId = null;
    }
  }

  function removePostFromArray(postsArray, postId) {
    return postsArray.filter(p => {
      if (p.id === postId) return false;
      // Also filter out children of deleted post (they'll be orphaned)
      if (p.parent_post_id === postId) return false;
      return true;
    });
  }
</script>

{#snippet renderPost(p, depth = 0)}
  <article 
    class="post" 
    class:reported={p.is_reported}
    class:collapsed={collapsedPosts.has(p.id)}
    style="--depth: {Math.min(depth, maxDepth)}"
  >
    {#if depth > 0}
      <button 
        class="collapse-line"
        on:click={() => toggleCollapse(p.id)}
        title={collapsedPosts.has(p.id) ? 'Expand thread' : 'Collapse thread'}
      ></button>
    {/if}
    
    <div class="post-main">
      {#if p.username}
        <a href="/u/{p.username}" class="post-avatar-link">
          <div class="post-avatar">{(p.username || p.anon_hash || 'A').charAt(0).toUpperCase()}</div>
        </a>
      {:else}
        <div class="post-avatar">{(p.username || p.anon_hash || 'A').charAt(0).toUpperCase()}</div>
      {/if}
      <div class="post-body">
        <div class="post-header">
          {#if p.username}
            <a href="/u/{p.username}" class="post-author-link">@{p.username}</a>
          {:else}
            <span class="post-author anonymous">Anon-{p.anon_hash || '???'}</span>
          {/if}
          {#if p.tripcode}
            <span class="post-tripcode">!{p.tripcode}</span>
          {/if}
          <span class="post-time">{formatTime(p.created_at)}</span>
          {#if collapsedPosts.has(p.id)}
            <span class="collapsed-info">({countDescendants(p)} replies hidden)</span>
          {/if}
        </div>
        
        {#if !collapsedPosts.has(p.id)}
          <div class="post-content">{p.content}</div>
          
          <div class="post-actions">
            <button 
              class="action-btn upvote-btn" 
              class:upvoted={userUpvotes.has(p.id)}
              on:click={() => toggleUpvote(p)}
              disabled={!$isAuthenticated}
              title={$isAuthenticated ? (userUpvotes.has(p.id) ? 'Remove upvote' : 'Upvote') : 'Sign in to upvote'}
            >
              <span class="upvote-icon">{userUpvotes.has(p.id) ? '▲' : '△'}</span>
              <span class="upvote-count">{p.upvote_count || 0}</span>
            </button>
            
            {#if threadId && depth < maxDepth}
              <button 
                class="action-btn reply-btn"
                on:click={() => startReply(p)}
                disabled={!$isAuthenticated}
                title={$isAuthenticated ? 'Reply' : 'Sign in to reply'}
              >
                Reply {p.reply_count > 0 ? `(${p.reply_count})` : ''}
              </button>
            {/if}
            
            {#if $isAuthenticated}
              <button 
                class="action-btn report-btn"
                on:click={() => openReportModal(p)}
                title="Report spam"
              >
                Report
              </button>
            {/if}

            {#if canDeletePost(p)}
              <button 
                class="action-btn delete-btn"
                on:click={() => deletePost(p)}
                disabled={deletingPostId === p.id}
                title="Delete post"
              >
                <svg class="delete-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                  <polyline points="3 6 5 6 21 6"></polyline>
                  <path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"></path>
                  <line x1="10" y1="11" x2="10" y2="17"></line>
                  <line x1="14" y1="11" x2="14" y2="17"></line>
                </svg>
                {deletingPostId === p.id ? 'Deleting...' : 'Delete'}
              </button>
            {/if}

            {#if p.is_reported}
              <span class="reported-badge">Reported</span>
            {/if}
          </div>

          {#if replyingToPost?.id === p.id}
            <PostComposer 
              {threadId}
              {isSensitive}
              parentPostId={p.id}
              parentDepth={depth}
              replyingToAuthor={p.anon_hash}
              compact={true}
              on:cancel={cancelReply}
              on:reply={handleNewReply}
            />
          {/if}
        {/if}
      </div>
    </div>
    
    {#if !collapsedPosts.has(p.id) && p.children && p.children.length > 0}
      <div class="replies">
        {#each p.children as child (child.id)}
          {@render renderPost(child, depth + 1)}
        {/each}
      </div>
    {/if}
  </article>
{/snippet}

<div class="posts-container">
  {#each postTree as p (p.id)}
    {@render renderPost(p, 0)}
  {:else}
    <div class="empty-posts">
      <p>No posts yet</p>
      <span>Be the first to share something</span>
    </div>
  {/each}
</div>

{#if showReportModal && reportingPost}
  <ReportModal post={reportingPost} on:close={closeReportModal} />
{/if}

<style>
  .posts-container {
    display: flex;
    flex-direction: column;
  }

  .post {
    display: flex;
    flex-direction: column;
    padding: 0;
    border-bottom: 1px solid var(--border-color);
    transition: background 0.2s;
    position: relative;
  }

  /* Only top-level posts have bottom border */
  .replies .post {
    border-bottom: none;
  }

  .post-main {
    display: flex;
    gap: 12px;
    padding: 16px 20px;
    padding-left: calc(20px + var(--depth, 0) * 24px);
  }

  .post:hover > .post-main {
    background: var(--bg-hover);
  }

  .post.reported > .post-main {
    background: rgba(239, 68, 68, 0.05);
  }

  .post.collapsed > .post-main {
    padding-bottom: 8px;
  }

  /* Collapse line (Reddit-style thread line) */
  .collapse-line {
    position: absolute;
    left: calc(12px + (var(--depth, 0) - 1) * 24px);
    top: 0;
    bottom: 0;
    width: 20px;
    background: none;
    border: none;
    cursor: pointer;
    padding: 0;
    z-index: 1;
  }

  .collapse-line::before {
    content: '';
    position: absolute;
    left: 50%;
    top: 0;
    bottom: 0;
    width: 2px;
    background: var(--border-color);
    transition: background 0.2s;
  }

  .collapse-line:hover::before {
    background: var(--accent-color);
  }

  .collapsed-info {
    font-size: 14px;
    color: var(--text-secondary);
    font-style: italic;
  }

  .replies {
    display: flex;
    flex-direction: column;
  }

  .post-avatar-link {
    text-decoration: none;
    flex-shrink: 0;
  }

  .post-avatar-link:hover .post-avatar {
    opacity: 0.8;
    transform: scale(1.05);
  }

  .post-avatar {
    width: 40px;
    height: 40px;
    background: var(--btn-bg, #fff);
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 600;
    font-size: 16px;
    flex-shrink: 0;
    color: var(--btn-text, #000);
    transition: opacity 0.2s, transform 0.2s;
  }

  /* Smaller avatars for nested replies */
  .replies .post-avatar {
    width: 32px;
    height: 32px;
    font-size: 14px;
  }

  .post-body {
    flex: 1;
    min-width: 0;
  }

  .post-header {
    display: flex;
    align-items: center;
    gap: 8px;
    margin-bottom: 4px;
    flex-wrap: wrap;
  }

  .post-author {
    font-weight: 600;
    color: var(--text-primary);
    font-size: 14px;
  }

  .post-author-link {
    font-weight: 600;
    color: var(--text-primary);
    font-size: 14px;
    transition: color 0.2s;
  }

  .post-author-link:hover {
    color: var(--accent-color);
    text-decoration: none;
  }

  .post-author.anonymous {
    color: var(--text-secondary);
    font-weight: 500;
  }

  .post-tripcode {
    color: var(--accent-color);
    font-size: 14px;
  }

  .post-time {
    color: var(--text-secondary);
    font-size: 14px;
  }

  .post-time::before {
    content: '·';
    margin-right: 8px;
  }

  .post-content {
    color: var(--text-primary);
    font-size: 14px;
    line-height: 1.5;
    word-wrap: break-word;
    white-space: pre-wrap;
  }

  .replies .post-content {
    font-size: 14px;
  }

  .post-actions {
    display: flex;
    align-items: center;
    gap: 16px;
    margin-top: 12px;
  }

  .action-btn {
    background: none;
    border: none;
    color: var(--text-secondary);
    font-size: 14px;
    cursor: pointer;
    padding: 4px 8px;
    border-radius: 4px;
    transition: all 0.2s;
    display: flex;
    align-items: center;
    gap: 4px;
  }

  .action-btn:hover:not(:disabled) {
    background: var(--bg-secondary);
  }

  .action-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .upvote-btn {
    border: 1px solid var(--border-color);
    border-radius: 0;
    padding: 4px 12px;
  }

  .upvote-btn.upvoted {
    color: var(--text-primary);
    border-color: var(--text-primary);
    background: rgba(255, 255, 255, 0.1);
  }

  .upvote-icon {
    font-size: 14px;
  }

  .upvote-count {
    font-weight: 600;
  }

  .reply-btn:hover {
    color: var(--accent-color);
  }

  .report-btn:hover {
    color: #ef4444;
  }

  .delete-btn {
    color: var(--text-secondary);
  }

  .delete-btn:hover:not(:disabled) {
    color: #ef4444;
    background: rgba(239, 68, 68, 0.1);
  }

  .delete-btn:disabled {
    opacity: 0.5;
  }

  .delete-icon {
    width: 14px;
    height: 14px;
    flex-shrink: 0;
  }

  .reported-badge {
    font-size: 14px;
    color: #ef4444;
    background: rgba(239, 68, 68, 0.1);
    padding: 2px 8px;
    border-radius: 0;
  }

  .empty-posts {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  .empty-posts p {
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .empty-posts span {
    font-size: 14px;
  }

  /* Responsive */
  @media (max-width: 768px) {
    .post-main {
      padding: 12px 16px;
      padding-left: calc(16px + var(--depth, 0) * 16px);
      gap: 10px;
    }

    .collapse-line {
      left: calc(8px + (var(--depth, 0) - 1) * 16px);
    }

    .post-avatar {
      width: 36px;
      height: 36px;
      font-size: 14px;
    }

    .replies .post-avatar {
      width: 28px;
      height: 28px;
      font-size: 12px;
    }

    .post-header {
      gap: 6px;
      margin-bottom: 2px;
    }

    .post-author {
      font-size: 13px;
    }

    .post-tripcode,
    .post-time {
      font-size: 12px;
    }

    .post-content {
      font-size: 14px;
    }

    .replies .post-content {
      font-size: 13px;
    }

    .post-actions {
      gap: 12px;
      margin-top: 10px;
      flex-wrap: wrap;
    }

    .action-btn {
      font-size: 12px;
      padding: 6px 8px;
    }

    .upvote-btn {
      padding: 6px 10px;
    }

    .reported-badge {
      font-size: 10px;
      padding: 2px 6px;
    }

    .collapsed-info {
      font-size: 11px;
    }

    .empty-posts {
      padding: 32px 16px;
    }

    .empty-posts p {
      font-size: 14px;
    }

    .empty-posts span {
      font-size: 13px;
    }
  }

  @media (max-width: 480px) {
    .post-main {
      padding: 10px 12px;
      padding-left: calc(12px + var(--depth, 0) * 12px);
    }

    .collapse-line {
      left: calc(6px + (var(--depth, 0) - 1) * 12px);
    }

    .post-avatar {
      width: 32px;
      height: 32px;
      font-size: 12px;
    }

    .replies .post-avatar {
      width: 24px;
      height: 24px;
      font-size: 10px;
    }

    .post-content {
      font-size: 13px;
    }

    .post-actions {
      gap: 8px;
      justify-content: flex-start;
    }

    .post-time::before {
      content: '';
      margin-right: 0;
    }
  }
</style>
