<script>
  import { supabase } from '$lib/supabase';
  import { theme } from '$lib/stores';
  import ThreadList from '$components/ThreadList.svelte';

  export let params;
  let threads = [];
  let allThreads = [];
  let tag = null;
  let loading = true;
  let activeFilter = 'latest';
  let searchQuery = '';
  let showSearch = false;
  
  // Pagination
  const THREADS_PER_PAGE = 20;
  let currentPage = 1;
  let totalPages = 1;

  const filters = [
    { id: 'latest', label: 'Latest' },
    { id: 'top', label: 'Top' },
    { id: 'popular', label: 'Popular' }
  ];

  // Get paginated threads
  $: {
    totalPages = Math.ceil(allThreads.length / THREADS_PER_PAGE);
    const start = (currentPage - 1) * THREADS_PER_PAGE;
    const end = start + THREADS_PER_PAGE;
    threads = allThreads.slice(start, end);
  }

  // Load threads with tag
  async function loadThreads(filter) {
    loading = true;
    currentPage = 1;
    
    // Get threads that have this tag
    const { data: threadTags } = await supabase
      .from('thread_tags')
      .select('thread_id')
      .eq('tag_id', tag?.id);
    
    if (!threadTags || threadTags.length === 0) {
      allThreads = [];
      loading = false;
      return;
    }
    
    const threadIds = threadTags.map(t => t.thread_id);
    
    if (filter === 'latest') {
      const { data } = await supabase
        .from('threads')
        .select('*')
        .in('id', threadIds)
        .order('pinned', { ascending: false })
        .order('created_at', { ascending: false });
      allThreads = data || [];
    } else if (filter === 'top') {
      const { data: threadData } = await supabase
        .from('threads')
        .select('*')
        .in('id', threadIds);
      
      if (threadData && threadData.length > 0) {
        const { data: postStats } = await supabase
          .from('posts')
          .select('thread_id, upvote_count')
          .in('thread_id', threadIds);
        
        const threadUpvotes = {};
        (postStats || []).forEach(p => {
          threadUpvotes[p.thread_id] = (threadUpvotes[p.thread_id] || 0) + (p.upvote_count || 0);
        });
        
        allThreads = threadData.sort((a, b) => {
          if (a.pinned && !b.pinned) return -1;
          if (!a.pinned && b.pinned) return 1;
          return (threadUpvotes[b.id] || 0) - (threadUpvotes[a.id] || 0);
        });
        
        allThreads = allThreads.map(t => ({ ...t, totalUpvotes: threadUpvotes[t.id] || 0 }));
      } else {
        allThreads = [];
      }
    } else if (filter === 'popular') {
      const { data: threadData } = await supabase
        .from('threads')
        .select('*')
        .in('id', threadIds);
      
      if (threadData && threadData.length > 0) {
        const { data: postStats } = await supabase
          .from('posts')
          .select('thread_id, upvote_count, created_at')
          .in('thread_id', threadIds);
        
        const threadScores = {};
        const now = new Date();
        (postStats || []).forEach(p => {
          const postAge = (now - new Date(p.created_at)) / (1000 * 60 * 60);
          const decayFactor = Math.pow(0.95, postAge / 24);
          const score = (p.upvote_count || 0) * decayFactor;
          threadScores[p.thread_id] = (threadScores[p.thread_id] || 0) + score;
        });
        
        allThreads = threadData.sort((a, b) => {
          if (a.pinned && !b.pinned) return -1;
          if (!a.pinned && b.pinned) return 1;
          return (threadScores[b.id] || 0) - (threadScores[a.id] || 0);
        });
        
        allThreads = allThreads.map(t => ({ ...t, totalUpvotes: Math.round(threadScores[t.id] || 0) }));
      } else {
        allThreads = [];
      }
    }
    
    loading = false;
  }

  async function setFilter(filterId) {
    activeFilter = filterId;
    await loadThreads(filterId);
  }

  function goToPage(page) {
    if (page >= 1 && page <= totalPages) {
      currentPage = page;
      window.scrollTo({ top: 0, behavior: 'smooth' });
    }
  }

  function toggleSearch() {
    showSearch = !showSearch;
    if (!showSearch) {
      searchQuery = '';
      loadThreads(activeFilter);
    }
  }

  function handleSearch(e) {
    if (e.key === 'Enter' && searchQuery.trim()) {
      const query = searchQuery.toLowerCase();
      allThreads = allThreads.filter(t => 
        t.title.toLowerCase().includes(query)
      );
      currentPage = 1;
    }
  }

  function clearSearch() {
    searchQuery = '';
    loadThreads(activeFilter);
  }

  $: if (params.name) {
    (async () => {
      loading = true;
      const { data } = await supabase
        .from('tags')
        .select('*')
        .eq('name', params.name)
        .single();
      
      tag = data;
      if (tag) {
        await loadThreads(activeFilter);
      } else {
        loading = false;
      }
    })();
  }

  function getPageNumbers() {
    const pages = [];
    const maxVisible = 5;
    
    if (totalPages <= maxVisible) {
      for (let i = 1; i <= totalPages; i++) pages.push(i);
    } else {
      pages.push(1);
      if (currentPage > 3) pages.push('...');
      
      const start = Math.max(2, currentPage - 1);
      const end = Math.min(totalPages - 1, currentPage + 1);
      
      for (let i = start; i <= end; i++) pages.push(i);
      
      if (currentPage < totalPages - 2) pages.push('...');
      pages.push(totalPages);
    }
    
    return pages;
  }
</script>

<svelte:head>
  <title>#{params.name} | Starseed Network</title>
</svelte:head>

<div class="tag-page" class:dark={$theme === 'dark'}>
  <div class="tag-header">
    <div class="header-top">
      <h1>#{params.name}</h1>
      <div class="inline-filters">
        {#each filters as filter}
          <button
            class="filter-link"
            class:active={activeFilter === filter.id}
            on:click={() => setFilter(filter.id)}
          >
            {filter.label}
          </button>
        {/each}
        <button class="search-btn" on:click={toggleSearch} title="Search threads">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <circle cx="11" cy="11" r="8"/>
            <path d="M21 21l-4.35-4.35"/>
          </svg>
        </button>
      </div>
    </div>
    
    {#if tag}
      <p class="tag-count">{tag.usage_count || 0} posts with this tag</p>
    {/if}

    {#if showSearch}
      <div class="search-bar">
        <input
          type="text"
          placeholder="Search threads..."
          bind:value={searchQuery}
          on:keydown={handleSearch}
          autofocus
        />
        {#if searchQuery}
          <button class="clear-btn" on:click={clearSearch}>×</button>
        {/if}
      </div>
    {/if}
  </div>

  {#if loading}
    <div class="loading">Loading threads...</div>
  {:else if !tag}
    <div class="empty-state">
      <p>Tag not found</p>
      <a href="/" class="back-link">Back to Home</a>
    </div>
  {:else if threads.length === 0}
    <div class="empty-state">
      <p>No threads found with this tag</p>
    </div>
  {:else}
    <ThreadList {threads} showStats={activeFilter !== 'latest'} />
    
    {#if totalPages > 1}
      <div class="pagination">
        <button 
          class="page-btn" 
          disabled={currentPage === 1}
          on:click={() => goToPage(currentPage - 1)}
        >
          Prev
        </button>
        
        {#each getPageNumbers() as page}
          {#if page === '...'}
            <span class="page-ellipsis">...</span>
          {:else}
            <button
              class="page-num"
              class:active={currentPage === page}
              on:click={() => goToPage(page)}
            >
              {page}
            </button>
          {/if}
        {/each}
        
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
</div>

<style>
  .tag-page {
    max-width: 800px;
    margin: 0 auto;
    padding: 20px;
  }

  .tag-header {
    margin-bottom: 24px;
  }

  .header-top {
    display: flex;
    align-items: center;
    gap: 16px;
    flex-wrap: wrap;
    margin-bottom: 8px;
  }

  h1 {
    font-size: 28px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0;
  }

  .tag-count {
    font-size: 14px;
    color: var(--text-secondary);
    margin: 0;
  }

  .inline-filters {
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .filter-link {
    background: none;
    border: none;
    color: var(--text-secondary);
    font-size: 14px;
    font-weight: 500;
    cursor: pointer;
    padding: 6px 12px;
    border-radius: 6px;
    transition: all 0.2s;
  }

  .filter-link:hover {
    color: var(--text-primary);
    background: var(--hover-bg);
  }

  .filter-link.active {
    color: var(--accent-color);
    background: var(--accent-bg);
  }

  .search-btn {
    background: none;
    border: 1px solid var(--border-color);
    color: var(--text-secondary);
    padding: 6px 10px;
    border-radius: 6px;
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: all 0.2s;
  }

  .search-btn:hover {
    color: var(--text-primary);
    border-color: var(--text-secondary);
  }

  .search-bar {
    display: flex;
    align-items: center;
    gap: 8px;
    margin-top: 12px;
  }

  .search-bar input {
    flex: 1;
    padding: 10px 14px;
    border: 1px solid var(--border-color);
    border-radius: 6px;
    font-size: 14px;
    background: var(--bg-primary);
    color: var(--text-primary);
  }

  .search-bar input:focus {
    outline: none;
    border-color: var(--accent-color);
  }

  .clear-btn {
    background: none;
    border: none;
    color: var(--text-secondary);
    font-size: 20px;
    cursor: pointer;
    padding: 4px 8px;
  }

  .loading {
    text-align: center;
    padding: 60px 20px;
    color: var(--text-secondary);
  }

  .empty-state {
    text-align: center;
    padding: 60px 20px;
    color: var(--text-secondary);
  }

  .back-link {
    display: inline-block;
    margin-top: 16px;
    color: var(--accent-color);
    text-decoration: none;
  }

  .back-link:hover {
    text-decoration: underline;
  }

  .pagination {
    display: flex;
    justify-content: center;
    align-items: center;
    gap: 8px;
    margin-top: 24px;
    padding: 16px 0;
  }

  .page-btn {
    padding: 8px 16px;
    border: 1px solid var(--border-color);
    border-radius: 6px;
    background: var(--bg-primary);
    color: var(--text-primary);
    font-size: 14px;
    cursor: pointer;
    transition: all 0.2s;
  }

  .page-btn:hover:not(:disabled) {
    background: var(--hover-bg);
    border-color: var(--text-secondary);
  }

  .page-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .page-num {
    min-width: 36px;
    height: 36px;
    border: 1px solid var(--border-color);
    border-radius: 6px;
    background: var(--bg-primary);
    color: var(--text-primary);
    font-size: 14px;
    cursor: pointer;
    transition: all 0.2s;
  }

  .page-num:hover {
    background: var(--hover-bg);
  }

  .page-num.active {
    background: var(--accent-color);
    color: white;
    border-color: var(--accent-color);
  }

  .page-ellipsis {
    color: var(--text-secondary);
    padding: 0 4px;
  }

  @media (max-width: 600px) {
    .tag-page {
      padding: 16px;
    }

    .header-top {
      flex-direction: column;
      align-items: flex-start;
    }

    h1 {
      font-size: 24px;
    }

    .inline-filters {
      width: 100%;
      justify-content: flex-start;
    }

    .pagination {
      flex-wrap: wrap;
    }
  }
</style>
