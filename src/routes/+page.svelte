<script>
  import { supabase } from '$lib/supabase';
  import { onMount } from 'svelte';
  import { goto } from '$app/navigation';
  import { page } from '$app/stores';
  import { isAuthenticated, currentUser, activeConversation, canPost, remainingPosts, POST_LIMIT, MAX_CONTENT_LENGTH } from '$lib/stores';
  import { formatTimeDetailed } from '$lib/utils';
  import { POSTS_PER_PAGE } from '$lib/constants';
  import { sanitizeText, sanitizeSearchQuery } from '$lib/sanitize';
  import MessagesTab from '$components/MessagesTab.svelte';
  
  // Get boards from layout data
  $: boards = $page.data?.boards || [];
  
  // User's joined boards for the composer
  let joinedBoards = [];
  
  let feed = [];
  let q = '';
  let results = [];
  let postContent = '';
  let postTitle = '';
  let selectedBoardId = '';
  let submittingPost = false;
  let postError = '';
  let searching = false;
  let searchExpanded = false;
  let composerExpanded = false;
  let searchInputEl;
  let loading = true;
  let hasSubscriptions = false;
  
  // Reactive validation for content length
  $: isContentTooLong = postContent.length > MAX_CONTENT_LENGTH;
  $: selectedBoard = joinedBoards.find(b => b.id === selectedBoardId);
  
  // Load user's joined boards
  const loadJoinedBoards = async () => {
    if (!$currentUser?.id) {
      joinedBoards = [];
      return;
    }
    
    const { data, error } = await supabase
      .from('board_subscriptions')
      .select('board_id, boards(id, slug, description, is_sensitive)')
      .eq('user_id', $currentUser.id);
    
    if (!error && data) {
      joinedBoards = data.map(s => s.boards).filter(Boolean);
    }
  };
  
  // Reload joined boards when user changes
  $: if ($currentUser?.id) {
    loadJoinedBoards();
  } else {
    joinedBoards = [];
  }
  
  // Main tabs: 'latest', 'popular', 'posts', 'messages'
  // Default to 'popular' for unauthenticated users, 'latest' for authenticated
  let activeTab = 'popular'; // Default to popular, will be set correctly in onMount
  
  // Filters for each tab
  let latestFilter = 'all'; // 'all', 'today', 'week'
  let popularFilter = 'week'; // 'today', 'week', 'month', 'all'
  let postsFilter = 'all'; // 'all', 'threads', 'replies'
  let messagesFilter = 'all'; // 'all', 'unread'
  
  // Reference to MessagesTab component
  let messagesTab;
  
  // Pagination
  let currentPage = 1;
  let totalPosts = 0;
  $: totalPages = Math.ceil(totalPosts / POSTS_PER_PAGE);

  // Load feed based on active tab
  const loadFeed = async (page = 1) => {
    loading = true;
    currentPage = page;
    const offset = (page - 1) * POSTS_PER_PAGE;
    
    if (activeTab === 'latest') {
      // Latest: posts from joined boards
      if ($isAuthenticated && $currentUser?.id) {
        const { data, error } = await supabase.rpc('get_user_feed_with_meta', { 
          uid: $currentUser.id,
          lim: POSTS_PER_PAGE,
          off: offset
        });
        
        if (!error && data) {
          feed = data.feed || [];
          totalPosts = data.total_count || 0;
          hasSubscriptions = data.has_subscriptions || false;
        } else {
          feed = [];
          totalPosts = 0;
          hasSubscriptions = false;
        }
      } else {
        // Not authenticated - show global latest
        const { data } = await supabase
          .from('posts')
          .select(`
            id, content, created_at, upvote_count, anon_hash, tripcode,
            thread:threads!inner(id, title, board:boards!inner(slug)),
            user:users(username)
          `)
          .order('created_at', { ascending: false })
          .range(offset, offset + POSTS_PER_PAGE - 1);
        
        feed = (data || []).map(p => ({
          ...p,
          thread_id: p.thread?.id,
          title: p.thread?.title,
          board: p.thread?.board?.slug,
          username: p.user?.username
        }));
        totalPosts = 100; // Approximate for non-auth
        hasSubscriptions = true;
      }
    } else if (activeTab === 'popular') {
      // Popular: global feed from all boards (single RPC call)
      const timeWindow = popularFilter === 'today' ? 1 : 
                        popularFilter === 'week' ? 7 : 
                        popularFilter === 'month' ? 30 : 365;
      
      const { data, error } = await supabase.rpc('get_popular_threads_with_meta', {
        lim: POSTS_PER_PAGE,
        off: offset,
        time_window_days: timeWindow
      });
      
      if (!error && data) {
        feed = data.feed || [];
        totalPosts = data.total_count || 0;
      } else {
        feed = [];
        totalPosts = 0;
      }
      hasSubscriptions = true;
    } else if (activeTab === 'posts') {
      // Posts: user's own posts only
      if ($isAuthenticated && $currentUser?.id) {
        let query = supabase
          .from('posts')
          .select(`
            id, content, created_at, upvote_count, anon_hash, tripcode, parent_post_id,
            thread:threads!inner(id, title, board:boards!inner(slug)),
            user:users(username)
          `, { count: 'exact' })
          .eq('user_id', $currentUser.id)
          .order('created_at', { ascending: false })
          .range(offset, offset + POSTS_PER_PAGE - 1);
        
        // Apply filter - use parent_post_id to determine if it's a thread starter or reply
        if (postsFilter === 'threads') {
          query = query.is('parent_post_id', null); // Thread starters have no parent
        } else if (postsFilter === 'replies') {
          query = query.not('parent_post_id', 'is', null); // Replies have a parent
        }
        
        const { data, count, error } = await query;
        
        if (!error) {
          feed = (data || []).map(p => ({
            ...p,
            thread_id: p.thread?.id,
            title: p.thread?.title,
            board: p.thread?.board?.slug,
            username: p.user?.username,
            is_thread_starter: p.parent_post_id === null
          }));
          totalPosts = count || 0;
        } else {
          console.error('Error loading posts:', error);
          feed = [];
          totalPosts = 0;
        }
        hasSubscriptions = true;
      } else {
        feed = [];
        totalPosts = 0;
        hasSubscriptions = false;
      }
    }
    
    loading = false;
  };
  
  // Switch main tab
  const setTab = (tab) => {
    if (activeTab !== tab) {
      activeTab = tab;
      if (tab === 'messages') {
        // Load conversations via the MessagesTab component
        messagesTab?.loadConversations();
      } else {
        // Close any open conversation when switching away from messages
        if ($activeConversation) {
          messagesTab?.closeChat();
        }
        loadFeed(1);
      }
    }
  };
  
  // Set filter for current tab
  const setFilter = (filter) => {
    if (activeTab === 'latest' && latestFilter !== filter) {
      latestFilter = filter;
      loadFeed(1);
    } else if (activeTab === 'popular' && popularFilter !== filter) {
      popularFilter = filter;
      loadFeed(1);
    } else if (activeTab === 'posts' && postsFilter !== filter) {
      postsFilter = filter;
      loadFeed(1);
    } else if (activeTab === 'messages' && messagesFilter !== filter) {
      messagesFilter = filter;
      // Filter conversations client-side or reload
    }
  };
  
  const goToPage = (page) => {
    if (page >= 1 && page <= totalPages) {
      loadFeed(page);
      window.scrollTo({ top: 0, behavior: 'smooth' });
    }
  };

  // Track if initial load happened to prevent double-loading
  let initialized = false;
  
  onMount(() => {
    initialized = true;
    // Set default tab based on auth status
    // Default to 'popular' for unauthenticated, 'latest' for authenticated
    activeTab = $isAuthenticated ? 'latest' : 'popular';
    loadFeed();
  });

  // Watch for auth changes after initialization
  let prevAuth = $isAuthenticated;
  $: if (initialized && $isAuthenticated !== prevAuth) {
    prevAuth = $isAuthenticated;
    // Switch to appropriate default tab when auth status changes
    if (!$isAuthenticated) {
      activeTab = 'popular';
    } else {
      activeTab = 'latest';
    }
    loadFeed();
  }

  const toggleSearch = () => {
    searchExpanded = !searchExpanded;
    if (searchExpanded) {
      composerExpanded = false;
      setTimeout(() => searchInputEl?.focus(), 50);
    } else {
      clearSearch();
    }
  };

  const toggleComposer = () => {
    composerExpanded = !composerExpanded;
    if (composerExpanded) {
      searchExpanded = false;
      clearSearch();
      postError = ''; // Clear any previous errors
    } else {
      // Reset form when closing
      postError = '';
    }
  };

  // Global search across all boards with debouncing
  let searchTimeout;
  const search = async () => {
    if (!q.trim()) {
      results = [];
      searching = false;
      return;
    }
    
    searching = true;
    
    // Clear previous timeout
    if (searchTimeout) {
      clearTimeout(searchTimeout);
    }
    
    // Debounce search by 300ms
    searchTimeout = setTimeout(async () => {
      const sanitizedQuery = sanitizeSearchQuery(q.trim());
      if (sanitizedQuery.length < 2) {
        results = [];
        searching = false;
        return;
      }
      
      const { data } = await supabase.rpc('search_posts', { 
        q: sanitizedQuery,
        lim: 50
      });
      results = data || [];
      searching = false;
    }, 300);
  };

  const clearSearch = () => {
    q = '';
    results = [];
    searching = false;
  };

  const submitPost = async () => {
    // Validate inputs
    if (!postContent.trim()) {
      postError = 'Please enter some content';
      return;
    }
    if (!postTitle.trim()) {
      postError = 'Please enter a title for your post';
      return;
    }
    if (!selectedBoardId) {
      postError = 'Please select a board';
      return;
    }
    if (!$isAuthenticated || !$currentUser) {
      postError = 'You must be signed in to post';
      return;
    }
    if (!$canPost) {
      postError = `Daily post limit reached (${POST_LIMIT} posts). Try again tomorrow.`;
      return;
    }
    if (postContent.length > MAX_CONTENT_LENGTH) {
      postError = `Content exceeds maximum length of ${MAX_CONTENT_LENGTH.toLocaleString()} characters`;
      return;
    }
    
    submittingPost = true;
    postError = '';
    
    try {
      // First create the thread
      const { data: thread, error: threadError } = await supabase
        .from('threads')
        .insert({
          board_id: selectedBoardId,
          title: postTitle.trim(),
          user_id: $currentUser.id
        })
        .select()
        .single();
      
      if (threadError) throw threadError;
      
      // Then create the post in the thread
      const { data: post, error: postError } = await supabase
        .from('posts')
        .insert({
          thread_id: thread.id,
          content: postContent.trim(),
          anon_hash: $currentUser.anon_hash,
          user_id: $currentUser.id,
          depth: 0
        })
        .select()
        .single();
      
      if (postError) throw postError;
      
      // Update user's post count
      await supabase
        .from('users')
        .update({ post_count: $currentUser.post_count + 1 })
        .eq('id', $currentUser.id);
      
      // Reset form
      postContent = '';
      postTitle = '';
      selectedBoardId = '';
      composerExpanded = false;
      
      // Navigate to the new thread
      goto(`/t/${thread.id}`);
      
    } catch (err) {
      console.error('Error creating post:', err);
      postError = 'Failed to create post. Please try again.';
    } finally {
      submittingPost = false;
    }
  };

  const goToThread = (threadId, postId = null) => {
    const url = postId ? `/t/${threadId}#post-${postId}` : `/t/${threadId}`;
    goto(url);
  };

  // Track which posts are expanded
  let expandedPosts = new Set();

  const toggleExpand = (postId) => {
    if (expandedPosts.has(postId)) {
      expandedPosts.delete(postId);
    } else {
      expandedPosts.add(postId);
    }
    expandedPosts = expandedPosts; // trigger reactivity
  };

  // Check if content needs truncation (more than 4 lines or 300 chars)
  const needsTruncation = (content) => {
    if (!content) return false;
    const lines = content.split('\n');
    return lines.length > 4 || content.length > 300;
  };

  // Get truncated content (first 4 lines)
  const getTruncatedContent = (content) => {
    if (!content) return '';
    const lines = content.split('\n');
    if (lines.length > 4) {
      return lines.slice(0, 4).join('\n');
    }
    if (content.length > 300) {
      return content.slice(0, 300);
    }
    return content;
  };
</script>

<div class="page">
  <!-- Page Header with inline Search & Post -->
  <div class="page-header">
    <div class="header-row">
      {#if searchExpanded}
        <div class="inline-search">
          <input 
            type="text" 
            bind:value={q}
            bind:this={searchInputEl}
            placeholder="Search posts..." 
            class="search-input-inline"
            on:keydown={(e) => e.key === 'Enter' && search()}
          />
          {#if q}
            <button class="search-action-btn" on:click={search} aria-label="Search">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                <polyline points="20,6 9,17 4,12"></polyline>
              </svg>
            </button>
          {/if}
          <button class="search-close-btn" on:click={toggleSearch} aria-label="Close search">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <line x1="18" y1="6" x2="6" y2="18"></line>
              <line x1="6" y1="6" x2="18" y2="18"></line>
            </svg>
          </button>
        </div>
      {:else}
        <h1>{$isAuthenticated ? 'Home' : 'Feed'}</h1>
        <div class="header-actions">
          {#if !$isAuthenticated}
            <!-- Filter dropdown inline for unauthenticated users -->
            <select class="filter-select-inline" bind:value={popularFilter} on:change={() => loadFeed(1)}>
              <option value="today">Today</option>
              <option value="week">This Week</option>
              <option value="month">This Month</option>
              <option value="all">All Time</option>
            </select>
          {/if}
          <button class="icon-btn" on:click={toggleSearch} title="Search">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <circle cx="11" cy="11" r="8"></circle>
              <line x1="21" y1="21" x2="16.65" y2="16.65"></line>
            </svg>
          </button>
          <button class="icon-btn post-icon-btn" on:click={toggleComposer} title="New Post" aria-label="New Post" class:active={composerExpanded}>
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <line x1="12" y1="5" x2="12" y2="19"></line>
              <line x1="5" y1="12" x2="19" y2="12"></line>
            </svg>
          </button>
        </div>
      {/if}
    </div>
    
    <!-- Main tabs with inline filters -->
    {#if $isAuthenticated && !searchExpanded}
      <div class="main-tabs-row">
        <div class="main-tabs">
          <button 
            class="main-tab" 
            class:active={activeTab === 'latest'}
            on:click={() => setTab('latest')}
          >
            Latest
          </button>
          <button 
            class="main-tab" 
            class:active={activeTab === 'popular'}
            on:click={() => setTab('popular')}
          >
            Popular
          </button>
          <button 
            class="main-tab" 
            class:active={activeTab === 'posts'}
            on:click={() => setTab('posts')}
          >
            Posts
          </button>
          <button 
            class="main-tab" 
            class:active={activeTab === 'messages'}
            on:click={() => setTab('messages')}
          >
            Messages
          </button>
        </div>
        
        <!-- Inline filters on the right -->
        <div class="tab-filters">
          {#if activeTab === 'latest'}
            <select class="filter-select" bind:value={latestFilter} on:change={() => loadFeed(1)}>
              <option value="all">All Time</option>
              <option value="today">Today</option>
              <option value="week">This Week</option>
            </select>
          {:else if activeTab === 'popular'}
            <select class="filter-select" bind:value={popularFilter} on:change={() => loadFeed(1)}>
              <option value="today">Today</option>
              <option value="week">This Week</option>
              <option value="month">This Month</option>
              <option value="all">All Time</option>
            </select>
          {:else if activeTab === 'posts'}
            <select class="filter-select" bind:value={postsFilter} on:change={() => loadFeed(1)}>
              <option value="all">All Posts</option>
              <option value="threads">Threads</option>
              <option value="replies">Replies</option>
            </select>
          {:else if activeTab === 'messages'}
            <select class="filter-select" bind:value={messagesFilter}>
              <option value="all">All</option>
              <option value="unread">Unread</option>
            </select>
          {/if}
        </div>
      </div>
    {/if}
  </div>

  <!-- Composer Panel (slides down below header) -->
  {#if composerExpanded}
    <div class="composer-panel">
      {#if !$isAuthenticated}
        <div class="composer-auth-required">
          <p>Sign in to create a post</p>
          <a href="/auth" class="sign-in-btn">Sign In</a>
        </div>
      {:else if !$canPost}
        <div class="composer-limit-reached">
          <p>Daily post limit reached ({POST_LIMIT} posts). Try again tomorrow.</p>
        </div>
      {:else}
        <div class="composer">
          <div class="composer-input">
            {#if postError}
              <div class="composer-error">{postError}</div>
            {/if}
            
            <!-- Post Title -->
            <input 
              type="text"
              bind:value={postTitle}
              placeholder="Post title"
              class="title-input"
              maxlength="200"
              disabled={submittingPost}
            />
            
            <!-- Post Content -->
            <textarea 
              bind:value={postContent}
              placeholder="What's on your mind?"
              rows="4"
              disabled={submittingPost}
            ></textarea>
            
            <div class="composer-footer">
              <div class="composer-meta">
                <span class="char-count" class:over-limit={isContentTooLong}>
                  {postContent.length.toLocaleString()} / {MAX_CONTENT_LENGTH.toLocaleString()}
                </span>
                <span class="posts-remaining">
                  {$remainingPosts} / {POST_LIMIT} posts today
                </span>
              </div>
              <div class="composer-actions">
                <!-- Board Selector inline with buttons - only joined boards -->
                {#if joinedBoards.length > 0}
                  <select 
                    bind:value={selectedBoardId} 
                    class="board-select-inline"
                    disabled={submittingPost}
                  >
                    <option value="">Select board...</option>
                    {#each joinedBoards as board}
                      <option value={board.id}>/{board.slug}/</option>
                    {/each}
                  </select>
                {:else}
                  <span class="no-boards-hint">Join a board first</span>
                {/if}
                <button class="cancel-btn" on:click={toggleComposer} disabled={submittingPost}>Cancel</button>
                <button 
                  class="post-btn" 
                  on:click={submitPost}
                  disabled={submittingPost || !postContent.trim() || !postTitle.trim() || !selectedBoardId || isContentTooLong || joinedBoards.length === 0}
                >
                  {submittingPost ? 'Posting...' : 'Post'}
                </button>
              </div>
            </div>
          </div>
        </div>
      {/if}
    </div>
  {/if}

  <!-- Messages Tab Content -->
  {#if $isAuthenticated && activeTab === 'messages'}
    <MessagesTab bind:this={messagesTab} filter={messagesFilter} />
  <!-- Feed Content (Latest, Popular, Posts tabs) -->
  {:else if activeTab !== 'messages' || !$isAuthenticated}
    {#if searching}
      <div class="results-section">
        <h2 class="results-title">Search Results <span class="results-hint">(all boards)</span></h2>
        {#if results.length > 0}
          {#each results as r}
            <div class="search-result">
              <div class="post-content">{sanitizeText(r.content)}</div>
              <a href={`/t/${r.thread_id}`} class="post-link">View thread</a>
            </div>
          {/each}
        {:else}
          <div class="no-results">
            <p>No results found for "{q}"</p>
          </div>
        {/if}
        <button class="back-btn" on:click={clearSearch}>Back to feed</button>
      </div>
    {:else if loading}
      <div class="loading-state">
        <p>Loading your feed...</p>
      </div>
    {:else if !hasSubscriptions && $isAuthenticated && activeTab === 'latest'}
      <!-- User is logged in but has no subscriptions (only for Latest tab) -->
      <div class="empty-feed">
        <p>Join boards to see posts</p>
        <span>Your Latest feed shows posts from boards you've joined</span>
        <a href="/boards" class="discover-btn">Discover Boards</a>
      </div>
    {:else}
    <!-- Feed -->
    <div class="feed">
      {#each feed as p}
        <article class="post">
          <div class="post-body">
            <div class="post-header">
              <a href={`/b/${p.board}`} class="post-board">/{p.board}/</a>
              {#if p.title}
                <span class="post-separator">·</span>
                <a href={`/t/${p.thread_id}`} class="post-thread-title">{p.title}</a>
              {/if}
              <span class="post-separator">·</span>
              {#if p.username}
                <a href="/u/{p.username}" class="post-author-link">@{p.username}</a>
              {:else}
                <span class="post-author anonymous">Anon-{p.anon_hash || '???'}</span>
              {/if}
              {#if p.tripcode}
                <span class="post-tripcode">!{p.tripcode}</span>
              {/if}
              <span class="post-time">{formatTimeDetailed(p.created_at)}</span>
            </div>
            <div class="post-content">
              {#if needsTruncation(p.content) && !expandedPosts.has(p.id)}
                {sanitizeText(getTruncatedContent(p.content))}...
                <button class="show-more-btn" on:click|stopPropagation={() => toggleExpand(p.id)}>
                  Show more
                </button>
              {:else}
                {sanitizeText(p.content)}
                {#if needsTruncation(p.content) && expandedPosts.has(p.id)}
                  <button class="show-more-btn" on:click|stopPropagation={() => toggleExpand(p.id)}>
                    Show less
                  </button>
                {/if}
              {/if}
            </div>
            <div class="post-actions">
              <button class="action-btn" on:click={() => goToThread(p.thread_id, p.id)}>
                Reply {p.reply_count > 0 ? `(${p.reply_count})` : ''}
              </button>
              <button class="action-btn">
                <span class="upvote-icon">△</span> {p.upvote_count || 0}
              </button>
              <button class="action-btn" on:click={() => goToThread(p.thread_id)}>View Thread</button>
            </div>
          </div>
        </article>
      {:else}
        <div class="empty-feed">
          {#if activeTab === 'posts'}
            <p>No posts yet</p>
            <span>You haven't created any posts yet</span>
          {:else if activeTab === 'popular'}
            <p>No popular posts</p>
            <span>Check back soon for trending discussions</span>
          {:else if activeTab === 'latest'}
            <p>No posts yet</p>
            <span>{$isAuthenticated ? 'Your joined boards have no posts yet' : 'Check back soon for new posts'}</span>
            {#if $isAuthenticated}
              <a href="/boards" class="discover-btn">Browse Boards</a>
            {/if}
          {:else}
            <p>No posts yet</p>
            <span>Check back soon</span>
          {/if}
        </div>
      {/each}
    </div>
    
    <!-- Pagination -->
    {#if totalPages > 1}
      <div class="pagination">
        <button 
          class="page-btn" 
          disabled={currentPage === 1}
          on:click={() => goToPage(currentPage - 1)}
        >
          Prev
        </button>
        
        <div class="page-numbers">
          {#each Array(totalPages) as _, i}
            {#if i + 1 === 1 || i + 1 === totalPages || (i + 1 >= currentPage - 1 && i + 1 <= currentPage + 1)}
              <button 
                class="page-num" 
                class:active={currentPage === i + 1}
                on:click={() => goToPage(i + 1)}
              >
                {i + 1}
              </button>
            {:else if i + 1 === currentPage - 2 || i + 1 === currentPage + 2}
              <span class="page-ellipsis">...</span>
            {/if}
          {/each}
        </div>
        
        <button 
          class="page-btn" 
          disabled={currentPage === totalPages}
          on:click={() => goToPage(currentPage + 1)}
        >
          Next
        </button>
      </div>
    {/if}
    {/if}
  {/if}
</div>

<style>
  .page {
    min-height: 100%;
  }

  /* Page Header */
  .page-header {
    position: sticky;
    top: 57px;
    background: var(--header-bg);
    backdrop-filter: blur(12px);
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
    z-index: 10;
  }

  .header-row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
  }

  .page-header h1 {
    font-size: 20px;
    font-weight: 700;
    color: var(--text-primary);
  }

  .header-actions {
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .filter-select-inline {
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 4px;
    padding: 6px 28px 6px 10px;
    font-size: 13px;
    color: var(--text-primary);
    cursor: pointer;
    outline: none;
    appearance: none;
    background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' viewBox='0 0 24 24' fill='none' stroke='%23888' stroke-width='2'%3E%3Cpolyline points='6,9 12,15 18,9'%3E%3C/polyline%3E%3C/svg%3E");
    background-repeat: no-repeat;
    background-position: right 8px center;
    transition: border-color 0.2s;
  }

  .filter-select-inline:hover {
    border-color: var(--text-secondary);
  }

  .filter-select-inline:focus {
    border-color: var(--text-primary);
  }

  /* Main Tabs Row with inline filters */
  .main-tabs-row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    margin-top: 12px;
    margin-left: -20px;
    margin-right: -20px;
    padding: 0 20px;
  }

  .main-tabs {
    display: flex;
    gap: 0;
  }

  .main-tab {
    background: transparent;
    border: none;
    padding: 12px 18px;
    font-size: 14px;
    font-weight: 500;
    color: var(--text-secondary);
    cursor: pointer;
    position: relative;
    transition: color 0.2s;
    border-radius: 0;
  }

  .main-tab:hover {
    color: var(--text-primary);
  }

  .main-tab.active {
    color: var(--text-primary);
    font-weight: 600;
  }

  .main-tab.active::after {
    content: '';
    position: absolute;
    bottom: 0;
    left: 0;
    right: 0;
    height: 2px;
    background: var(--text-primary);
  }

  /* Tab Filters (dropdown on right) */
  .tab-filters {
    display: flex;
    align-items: center;
    padding-right: 4px;
  }

  .filter-select {
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 4px;
    padding: 6px 28px 6px 10px;
    font-size: 13px;
    color: var(--text-primary);
    cursor: pointer;
    outline: none;
    appearance: none;
    background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' viewBox='0 0 24 24' fill='none' stroke='%23888' stroke-width='2'%3E%3Cpolyline points='6,9 12,15 18,9'%3E%3C/polyline%3E%3C/svg%3E");
    background-repeat: no-repeat;
    background-position: right 8px center;
  }

  .filter-select:hover {
    border-color: var(--text-secondary);
  }

  .filter-select:focus {
    border-color: var(--text-primary);
  }


  .icon-btn {
    background: transparent;
    border: none;
    padding: 8px;
    cursor: pointer;
    color: var(--text-secondary);
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: background 0.2s, color 0.2s;
  }

  .icon-btn:hover {
    background: var(--bg-hover);
    color: var(--text-primary);
  }

  .post-icon-btn.active {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
  }

  /* Inline Search */
  .inline-search {
    display: flex;
    align-items: center;
    gap: 8px;
    flex: 1;
  }

  .search-input-inline {
    flex: 1;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 0;
    padding: 8px 12px;
    color: var(--text-primary);
    font-size: 14px;
    outline: none;
    transition: border-color 0.2s;
  }

  .search-input-inline:focus {
    border-color: var(--text-primary);
  }

  .search-action-btn,
  .search-close-btn {
    background: transparent;
    border: none;
    padding: 6px;
    cursor: pointer;
    color: var(--text-secondary);
    display: flex;
    align-items: center;
    justify-content: center;
    transition: color 0.2s;
  }

  .search-action-btn:hover {
    color: var(--accent-color);
  }

  .search-close-btn:hover {
    color: var(--text-primary);
  }

  /* Composer Panel */
  .composer-panel {
    border-bottom: 1px solid var(--border-color);
    background: var(--bg-primary);
  }

  .composer-auth-required,
  .composer-limit-reached {
    text-align: center;
    padding: 24px 20px;
  }

  .composer-auth-required p,
  .composer-limit-reached p {
    color: var(--text-secondary);
    margin-bottom: 12px;
    font-size: 14px;
  }

  .composer-limit-reached {
    background: rgba(239, 68, 68, 0.1);
    color: #ef4444;
  }

  .composer-error {
    background: rgba(239, 68, 68, 0.1);
    border: 1px solid rgba(239, 68, 68, 0.3);
    color: #ef4444;
    padding: 10px 14px;
    border-radius: 8px;
    font-size: 14px;
    margin-bottom: 12px;
  }

  .title-input {
    width: 100%;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    padding: 10px 12px;
    color: var(--text-primary);
    font-size: 14px;
    outline: none;
    margin-bottom: 8px;
  }

  .title-input:focus {
    border-color: var(--text-primary);
  }

  .title-input:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .board-select-inline {
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 0;
    padding: 8px 12px;
    color: var(--text-primary);
    font-size: 14px;
    outline: none;
    cursor: pointer;
    margin-right: 8px;
  }

  .board-select-inline:focus {
    border-color: var(--text-primary);
  }

  .board-select-inline:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .no-boards-hint {
    color: var(--text-secondary);
    font-size: 13px;
    margin-right: 8px;
  }

  .composer-footer {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding-top: 12px;
  }

  .composer-meta {
    display: flex;
    align-items: center;
    gap: 16px;
    font-size: 13px;
    color: var(--text-secondary);
  }

  .char-count.over-limit {
    color: #ef4444;
    font-weight: 600;
  }

  .posts-remaining {
    color: var(--text-secondary);
  }

  .sign-in-btn {
    display: inline-block;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 8px 20px;
    border-radius: 0;
    font-weight: 600;
    font-size: 14px;
    text-decoration: none;
  }

  .sign-in-btn:hover {
    opacity: 0.9;
  }

  .cancel-btn {
    background: transparent;
    color: var(--text-secondary);
    border: 1px solid var(--border-color);
    padding: 8px 16px;
    border-radius: 0;
    font-weight: 600;
    font-size: 14px;
    cursor: pointer;
    transition: background 0.2s;
    margin-right: 8px;
  }

  .cancel-btn:hover {
    background: var(--bg-hover);
  }

  /* Results */
  .results-section {
    padding: 16px 20px;
  }

  .results-title {
    font-size: 18px;
    font-weight: 700;
    margin-bottom: 16px;
    color: var(--text-primary);
  }

  .results-hint {
    font-size: 12px;
    font-weight: 400;
    color: var(--text-secondary);
  }

  .search-result {
    padding: 16px;
    border: 1px solid var(--border-color);
    margin-bottom: 12px;
    transition: background 0.2s;
  }

  .search-result:hover {
    background: var(--bg-hover);
  }

  .no-results {
    padding: 32px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  .back-btn {
    background: transparent;
    color: var(--accent-color);
    border: none;
    padding: 12px 0;
    font-size: 14px;
    cursor: pointer;
  }

  .back-btn:hover {
    text-decoration: underline;
  }

  /* Loading State */
  .loading-state {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  /* Composer */
  .composer {
    display: flex;
    gap: 12px;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
  }


  .composer-input {
    flex: 1;
    display: flex;
    flex-direction: column;
  }

  .composer-input textarea {
    background: transparent;
    border: none;
    color: var(--text-primary);
    font-size: 18px;
    resize: none;
    outline: none;
    padding: 8px 0;
  }

  .composer-actions {
    display: flex;
    justify-content: flex-end;
    padding-top: 12px;
    border-top: 1px solid var(--border-color);
  }

  .post-btn {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    border: none;
    padding: 8px 20px;
    border-radius: 0;
    font-weight: 700;
    font-size: 14px;
    cursor: pointer;
    transition: opacity 0.2s;
  }

  .post-btn:hover:not(:disabled) {
    opacity: 0.9;
  }

  .post-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  /* Feed */
  .feed {
    display: flex;
    flex-direction: column;
  }

  .post {
    display: flex;
    gap: 12px;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
    transition: background 0.2s;
  }

  .post:hover {
    background: var(--bg-hover);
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
    font-weight: 700;
    color: var(--text-primary);
  }

  .post-author-link {
    font-weight: 700;
    color: var(--text-primary);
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

  .post-board {
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 600;
    transition: color 0.2s;
  }

  .post-board:hover {
    color: var(--accent-color);
    text-decoration: none;
  }

  .post-separator {
    color: var(--text-secondary);
    font-size: 14px;
  }

  .post-time {
    color: var(--text-secondary);
    font-size: 14px;
    margin-left: auto;
  }

  .post-content {
    color: var(--text-primary);
    font-size: 14px;
    line-height: 1.5;
    word-wrap: break-word;
    white-space: pre-wrap;
  }

  .show-more-btn {
    background: none;
    border: none;
    color: var(--text-secondary);
    font-size: 14px;
    cursor: pointer;
    padding: 0;
    margin-left: 4px;
    font-weight: 500;
    transition: color 0.2s;
  }

  .show-more-btn:hover {
    color: var(--accent-color);
    text-decoration: underline;
  }

  .post-thread-title {
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 500;
    max-width: 200px;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .post-thread-title:hover {
    color: var(--accent-color);
    text-decoration: none;
  }

  .post-actions {
    display: flex;
    gap: 48px;
    margin-top: 12px;
  }

  .action-btn {
    background: none;
    border: none;
    color: var(--text-secondary);
    font-size: 14px;
    cursor: pointer;
    padding: 4px 0;
    transition: color 0.2s;
  }

  .action-btn:hover {
    color: var(--accent-color);
  }

  .upvote-icon {
    font-size: 14px;
  }

  .post-link {
    display: block;
    margin-top: 8px;
    color: var(--accent-color);
    font-size: 14px;
  }

  /* Empty State */
  .empty-feed {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }


  .empty-feed p {
    font-size: 18px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .empty-feed span {
    font-size: 14px;
    display: block;
    margin-bottom: 16px;
  }

  .discover-btn {
    display: inline-block;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 10px 20px;
    border-radius: 0;
    font-size: 14px;
    font-weight: 600;
    transition: opacity 0.2s;
  }

  .discover-btn:hover {
    opacity: 0.9;
    text-decoration: none;
  }

  /* Pagination */
  .pagination {
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 8px;
    padding: 20px;
    border-top: 1px solid var(--border-color);
  }

  .page-btn {
    padding: 8px 16px;
    border: 1px solid var(--border-color);
    background: var(--bg-primary);
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 500;
    cursor: pointer;
    transition: all 0.2s;
  }

  .page-btn:hover:not(:disabled) {
    background: var(--bg-hover);
  }

  .page-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .page-numbers {
    display: flex;
    align-items: center;
    gap: 4px;
  }

  .page-num {
    min-width: 36px;
    padding: 8px 12px;
    border: 1px solid var(--border-color);
    background: var(--bg-primary);
    color: var(--text-secondary);
    font-size: 14px;
    cursor: pointer;
    transition: all 0.2s;
  }

  .page-num:hover {
    background: var(--bg-hover);
  }

  .page-num.active {
    background: var(--text-primary);
    color: var(--bg-primary);
    border-color: var(--text-primary);
  }

  .page-ellipsis {
    padding: 8px 4px;
    color: var(--text-secondary);
  }

  /* =====================
     RESPONSIVE STYLES
     ===================== */
  @media (max-width: 768px) {
    .page-header {
      position: sticky;
      top: 49px;
      padding: 12px 16px;
    }

    .page-header h1 {
      font-size: 18px;
    }

    .header-actions {
      gap: 4px;
    }

    .filter-select-inline {
      padding: 5px 24px 5px 8px;
      font-size: 12px;
    }

    .icon-btn {
      padding: 6px;
    }

    .icon-btn svg {
      width: 18px;
      height: 18px;
    }

    .search-input-inline {
      padding: 8px 10px;
      font-size: 16px; /* Prevents iOS zoom on focus */
    }

    /* Main Tabs Row */
    .main-tabs-row {
      margin-left: -16px;
      margin-right: -16px;
      padding: 0 16px;
    }

    .main-tab {
      padding: 10px 14px;
      font-size: 13px;
    }

    .filter-select {
      padding: 5px 24px 5px 8px;
      font-size: 12px;
    }


    /* Results */
    .results-section {
      padding: 12px 16px;
    }

    .results-title {
      font-size: 16px;
    }

    /* Composer */
    .composer {
      padding: 12px 16px;
      gap: 10px;
    }


    .composer-input textarea {
      font-size: 16px;
      padding: 6px 0;
    }

    .composer-footer {
      flex-direction: column;
      gap: 12px;
    }

    .composer-meta {
      width: 100%;
      justify-content: space-between;
    }

    .composer-actions {
      width: 100%;
      padding-top: 10px;
      flex-wrap: wrap;
      gap: 8px;
    }

    .board-select-inline {
      flex: 1;
      min-width: 120px;
      margin-right: 0;
    }

    .post-btn {
      padding: 10px 18px;
    }

    .cancel-btn {
      padding: 10px 14px;
    }

    .title-input {
      font-size: 16px; /* Prevents iOS zoom */
    }

    /* Feed posts */
    .post {
      padding: 12px 16px;
      gap: 10px;
    }


    .post-header {
      gap: 6px;
      margin-bottom: 2px;
    }

    .post-author {
      font-size: 14px;
    }

    .post-tripcode,
    .post-board,
    .post-time {
      font-size: 13px;
    }

    .post-content {
      font-size: 14px;
    }

    .post-thread-title {
      max-width: 150px;
      font-size: 13px;
    }

    .post-actions {
      gap: 24px;
      margin-top: 10px;
    }

    .action-btn {
      font-size: 12px;
      padding: 6px 0;
    }

    /* Empty state */
    .empty-feed {
      padding: 32px 16px;
    }

    .empty-feed p {
      font-size: 16px;
    }

    .empty-feed span {
      font-size: 13px;
    }

    .pagination {
      padding: 16px;
      gap: 6px;
    }

    .page-btn {
      padding: 6px 12px;
      font-size: 13px;
    }

    .page-num {
      min-width: 32px;
      padding: 6px 10px;
      font-size: 13px;
    }
  }

  @media (max-width: 480px) {
    .page-header {
      top: 45px;
      padding: 10px 12px;
    }

    .page-header h1 {
      font-size: 16px;
    }

    .header-actions {
      gap: 2px;
    }

    .filter-select-inline {
      padding: 4px 22px 4px 6px;
      font-size: 11px;
    }

    .icon-btn {
      padding: 5px;
    }

    .icon-btn svg {
      width: 16px;
      height: 16px;
    }

    /* Main Tabs Row */
    .main-tabs-row {
      margin-left: -12px;
      margin-right: -12px;
      padding: 0 8px;
      flex-wrap: wrap;
      gap: 8px;
    }

    .main-tabs {
      flex-wrap: wrap;
    }

    .main-tab {
      padding: 8px 10px;
      font-size: 12px;
    }

    .tab-filters {
      padding-bottom: 8px;
    }

    .filter-select {
      padding: 4px 22px 4px 6px;
      font-size: 11px;
    }


    .composer {
      padding: 10px 12px;
    }

    .post {
      padding: 10px 12px;
    }

    .post-actions {
      gap: 16px;
      justify-content: space-between;
    }

    .post-time::before {
      content: '';
      margin-right: 0;
    }

    .pagination {
      padding: 12px;
    }

    .page-numbers {
      gap: 2px;
    }

    .page-num {
      min-width: 28px;
      padding: 6px 8px;
      font-size: 12px;
    }
  }
</style>
