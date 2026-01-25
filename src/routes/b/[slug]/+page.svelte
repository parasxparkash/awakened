<script>
  import { supabase } from '$lib/supabase';
  import { isAuthenticated, currentUser } from '$lib/stores';
  import { goto } from '$app/navigation';
  import ThreadList from '$components/ThreadList.svelte';

  export let params;
  let threads = [];
  let allThreads = [];
  let board;
  let activeFilter = 'latest';
  let loading = false;
  let searchQuery = '';
  let showSearch = false;
  
  // Subscription state
  let isSubscribed = false;
  let subscriptionLoading = false;
  
  // Tab state
  let activeTab = 'threads'; // 'threads', 'members', or 'settings'
  
  // Members state
  let members = [];
  let membersLoading = false;
  let isModerator = false;
  let isCreator = false; // Board creator (admin)
  let roleChanging = null; // user_id of member whose role is being changed
  let removingMemberId = null; // user_id of member being removed
  
  // Settings state
  let settingsDescription = '';
  let settingsIsSensitive = false;
  let settingsSaving = false;
  let settingsDeleting = false;
  
  // Pagination
  const THREADS_PER_PAGE = 20;
  let currentPage = 1;
  let totalPages = 1;

  const filters = [
    { id: 'latest', label: 'Latest' },
    { id: 'top', label: 'Top' },
    { id: 'popular', label: 'Popular' }
  ];

  // Check if user is subscribed to this board
  const checkSubscription = async () => {
    if (!$isAuthenticated || !$currentUser?.id || !board?.id) {
      isSubscribed = false;
      return;
    }
    
    const { data } = await supabase
      .from('board_subscriptions')
      .select('id')
      .eq('user_id', $currentUser.id)
      .eq('board_id', board.id)
      .single();
    
    isSubscribed = !!data;
  };

  // Toggle subscription
  const toggleSubscription = async () => {
    if (!$isAuthenticated || !$currentUser?.id) {
      goto('/auth/login');
      return;
    }

    if (!board?.id) return;
    
    subscriptionLoading = true;
    
    try {
      if (isSubscribed) {
        // Unsubscribe
        await supabase.rpc('unsubscribe_from_board', { 
          uid: $currentUser.id, 
          bid: board.id 
        });
        isSubscribed = false;
        board.member_count = Math.max(0, (board.member_count || 1) - 1);
      } else {
        // Subscribe
        await supabase.rpc('subscribe_to_board', { 
          uid: $currentUser.id, 
          bid: board.id 
        });
        isSubscribed = true;
        board.member_count = (board.member_count || 0) + 1;
      }
      // Trigger reactivity
      board = board;
    } catch (err) {
      console.error('Subscription error:', err);
    }
    
    subscriptionLoading = false;
  };

  // Check subscription when auth state changes or board loads
  $: if ($isAuthenticated && $currentUser?.id && board?.id) {
    checkSubscription();
    checkModerator();
    checkCreator();
  }
  
  // Check if current user is a moderator of this board
  const checkModerator = async () => {
    if (!$isAuthenticated || !$currentUser?.id || !board?.id) {
      isModerator = false;
      return;
    }
    
    const { data } = await supabase.rpc('is_board_moderator', { board_uuid: board.id });
    isModerator = !!data;
  };
  
  // Check if current user is the board creator
  const checkCreator = async () => {
    if (!$isAuthenticated || !$currentUser?.id || !board?.id) {
      isCreator = false;
      return;
    }
    
    const { data } = await supabase.rpc('is_board_creator', { board_uuid: board.id });
    isCreator = !!data;
    
    // Initialize settings when creator is detected
    if (isCreator && activeTab === 'settings') {
      settingsDescription = board.description || '';
      settingsIsSensitive = board.is_sensitive || false;
    }
  };
  
  // Load members of this board
  const loadMembers = async () => {
    if (!board?.id) return;
    
    membersLoading = true;
    const { data, error } = await supabase.rpc('get_board_members', { board_uuid: board.id });
    
    if (!error && data) {
      members = data;
    } else {
      members = [];
    }
    membersLoading = false;
  };
  
  // Change member role
  const changeMemberRole = async (userId, newRole) => {
    if (!board?.id || !isModerator) return;
    
    roleChanging = userId;
    
    try {
      const { error } = await supabase.rpc('change_member_role', {
        target_user_id: userId,
        target_board_id: board.id,
        new_role: newRole
      });
      
      if (error) {
        alert(error.message || 'Failed to change role');
      } else {
        await loadMembers();
      }
    } catch (err) {
      console.error('Role change error:', err);
      alert('Failed to change role. Please try again.');
    }
    
    roleChanging = null;
  };

  // Remove member (admins only, not creator)
  const removeMember = async (userId) => {
    if (!board?.id || !isModerator || userId === board?.creator_id) return;
    if (!confirm('Remove this member from the board? They can rejoin later.')) return;

    removingMemberId = userId;
    try {
      const { error } = await supabase.rpc('remove_board_member', {
        target_user_id: userId,
        p_board_id: board.id
      });
      if (error) throw error;
      await loadMembers();
      board.member_count = Math.max(0, (board.member_count || 1) - 1);
      board = board;
    } catch (err) {
      console.error('Remove member error:', err);
      alert(err?.message || 'Failed to remove member.');
    }
    removingMemberId = null;
  };
  
  // Switch tab
  const switchTab = (tab) => {
    activeTab = tab;
    if (tab === 'members' && members.length === 0) {
      loadMembers();
    }
    if (tab === 'settings' && isCreator && board) {
      settingsDescription = board.description || '';
      settingsIsSensitive = board.is_sensitive || false;
    }
  };
  
  // Save board settings
  const saveSettings = async () => {
    if (!board?.id || !isCreator) return;
    
    settingsSaving = true;
    try {
      const { error } = await supabase.rpc('update_board_settings', {
        p_board_id: board.id,
        p_description: settingsDescription.trim() || null,
        p_is_sensitive: settingsIsSensitive
      });
      
      if (error) {
        alert(error.message || 'Failed to update settings');
      } else {
        // Update local board object
        board.description = settingsDescription.trim() || null;
        board.is_sensitive = settingsIsSensitive;
        board = board; // Trigger reactivity
        alert('Settings saved successfully');
      }
    } catch (err) {
      console.error('Save settings error:', err);
      alert('Failed to save settings. Please try again.');
    }
    settingsSaving = false;
  };
  
  // Delete board
  const deleteBoard = async () => {
    if (!board?.id || !isCreator) return;
    
    const confirmMessage = `Are you sure you want to delete this board?\n\nThis will permanently delete:\n- All threads\n- All posts\n- All member subscriptions\n\nThis action cannot be undone.`;
    if (!confirm(confirmMessage)) return;
    
    const finalConfirm = prompt('Type the board slug to confirm deletion:');
    if (finalConfirm !== board.slug) {
      alert('Board slug does not match. Deletion cancelled.');
      return;
    }
    
    settingsDeleting = true;
    try {
      const { error } = await supabase.rpc('delete_board', {
        p_board_id: board.id
      });
      
      if (error) {
        alert(error.message || 'Failed to delete board');
      } else {
        alert('Board deleted successfully');
        goto('/boards');
      }
    } catch (err) {
      console.error('Delete board error:', err);
      alert('Failed to delete board. Please try again.');
    }
    settingsDeleting = false;
  };

  // Get paginated threads
  $: {
    totalPages = Math.ceil(allThreads.length / THREADS_PER_PAGE);
    const start = (currentPage - 1) * THREADS_PER_PAGE;
    const end = start + THREADS_PER_PAGE;
    threads = allThreads.slice(start, end);
  }

  // Load threads based on filter using optimized RPC functions with fallback
  async function loadThreads(filter) {
    if (!board) return;
    loading = true;
    currentPage = 1;
    const offset = (currentPage - 1) * THREADS_PER_PAGE;
    
    try {
      if (filter === 'latest') {
        // Latest: Try RPC function first, fallback to regular query
        const { data, error } = await supabase.rpc('get_board_threads_latest', {
          p_board_id: board.id,
          lim: THREADS_PER_PAGE * 10,
          off: offset
        });
        
        if (error) {
          // Fallback to regular query if RPC doesn't exist
          const { data: threadData } = await supabase
            .from('threads')
            .select('*')
            .eq('board_id', board.id)
            .order('pinned', { ascending: false })
            .order('created_at', { ascending: false })
            .range(offset, offset + THREADS_PER_PAGE * 10 - 1);
          
          // Get upvote counts
          const threadIds = (threadData || []).map(t => t.id);
          if (threadIds.length > 0) {
            const { data: postData } = await supabase
              .from('posts')
              .select('thread_id, upvote_count')
              .in('thread_id', threadIds)
              .eq('is_hidden', false);
            
            const upvoteMap = {};
            (postData || []).forEach(p => {
              upvoteMap[p.thread_id] = (upvoteMap[p.thread_id] || 0) + (p.upvote_count || 0);
            });
            
            allThreads = (threadData || []).map(t => ({
              ...t,
              totalUpvotes: upvoteMap[t.id] || 0,
              total_upvotes: upvoteMap[t.id] || 0
            }));
          } else {
            allThreads = [];
          }
        } else {
          allThreads = (data || []).map(t => ({ ...t, totalUpvotes: Number(t.total_upvotes || 0) }));
        }
      } else if (filter === 'top') {
        // Top: Try RPC function first, fallback to regular query
        const { data, error } = await supabase.rpc('get_board_threads_top', {
          p_board_id: board.id,
          lim: THREADS_PER_PAGE * 10,
          off: offset
        });
        
        if (error) {
          // Fallback: get threads and sort by upvotes
          const { data: threadData } = await supabase
            .from('threads')
            .select('*')
            .eq('board_id', board.id)
            .range(offset, offset + THREADS_PER_PAGE * 10 - 1);
          
          const threadIds = (threadData || []).map(t => t.id);
          if (threadIds.length > 0) {
            const { data: postData } = await supabase
              .from('posts')
              .select('thread_id, upvote_count')
              .in('thread_id', threadIds)
              .eq('is_hidden', false);
            
            const upvoteMap = {};
            (postData || []).forEach(p => {
              upvoteMap[p.thread_id] = (upvoteMap[p.thread_id] || 0) + (p.upvote_count || 0);
            });
            
            allThreads = (threadData || []).map(t => ({
              ...t,
              totalUpvotes: upvoteMap[t.id] || 0,
              total_upvotes: upvoteMap[t.id] || 0
            })).sort((a, b) => {
              if (a.pinned && !b.pinned) return -1;
              if (!a.pinned && b.pinned) return 1;
              return (b.totalUpvotes || 0) - (a.totalUpvotes || 0);
            });
          } else {
            allThreads = [];
          }
        } else {
          allThreads = (data || []).map(t => ({ ...t, totalUpvotes: Number(t.total_upvotes || 0) }));
        }
      } else if (filter === 'popular') {
        // Popular: Try RPC function first, fallback to regular query
        const { data, error } = await supabase.rpc('get_board_threads_popular', {
          p_board_id: board.id,
          lim: THREADS_PER_PAGE * 10,
          off: offset,
          time_window_hours: 168 // 7 days
        });
        
        if (error) {
          // Fallback: get threads from last 7 days and calculate popularity
          const sevenDaysAgo = new Date();
          sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);
          
          const { data: threadData } = await supabase
            .from('threads')
            .select('*')
            .eq('board_id', board.id)
            .gte('created_at', sevenDaysAgo.toISOString())
            .range(offset, offset + THREADS_PER_PAGE * 10 - 1);
          
          const threadIds = (threadData || []).map(t => t.id);
          if (threadIds.length > 0) {
            const { data: postData } = await supabase
              .from('posts')
              .select('thread_id, upvote_count, created_at')
              .in('thread_id', threadIds)
              .eq('is_hidden', false)
              .gte('created_at', sevenDaysAgo.toISOString());
            
            const upvoteMap = {};
            const lastActivityMap = {};
            (postData || []).forEach(p => {
              upvoteMap[p.thread_id] = (upvoteMap[p.thread_id] || 0) + (p.upvote_count || 0);
              if (!lastActivityMap[p.thread_id] || new Date(p.created_at) > new Date(lastActivityMap[p.thread_id])) {
                lastActivityMap[p.thread_id] = p.created_at;
              }
            });
            
            allThreads = (threadData || []).map(t => {
              const hoursAgo = (Date.now() - new Date(lastActivityMap[t.id] || t.created_at).getTime()) / (1000 * 60 * 60);
              const popularityScore = (upvoteMap[t.id] || 0) / Math.pow(Math.max(hoursAgo, 0.1) + 2, 1.5);
              return {
                ...t,
                totalUpvotes: upvoteMap[t.id] || 0,
                total_upvotes: upvoteMap[t.id] || 0,
                popularity_score: popularityScore
              };
            }).sort((a, b) => {
              if (a.pinned && !b.pinned) return -1;
              if (!a.pinned && b.pinned) return 1;
              return (b.popularity_score || 0) - (a.popularity_score || 0);
            });
          } else {
            allThreads = [];
          }
        } else {
          allThreads = (data || []).map(t => ({ 
            ...t, 
            totalUpvotes: Number(t.total_upvotes || 0),
            popularity_score: Number(t.popularity_score || 0)
          }));
        }
      }
    } catch (err) {
      console.error('Error loading threads:', err);
      allThreads = [];
    }
    
    loading = false;
  }

  function setFilter(filter) {
    activeFilter = filter;
    loadThreads(filter);
  }

  function goToPage(page) {
    if (page >= 1 && page <= totalPages) {
      currentPage = page;
    }
  }

  function toggleSearch() {
    showSearch = !showSearch;
    if (!showSearch) {
      searchQuery = '';
    }
  }

  function handleSearch() {
    if (!searchQuery.trim()) return;
    // Filter threads by search query
    const query = searchQuery.toLowerCase();
    const filtered = allThreads.filter(t => 
      t.title.toLowerCase().includes(query)
    );
    allThreads = filtered;
    currentPage = 1;
  }

  function clearSearch() {
    searchQuery = '';
    loadThreads(activeFilter);
  }

  // get board
  supabase.from('boards').select('*').eq('slug', params.slug).single().then(({ data }) => {
    board = data;
    if (board && $isAuthenticated && $currentUser?.id) {
      checkSubscription();
    }
    loadThreads(activeFilter);
  });
</script>

<div class="board-page">
  <div class="board-header">
    <div class="header-top">
      <div class="title-filters">
        <h1>/{params.slug}/</h1>
        {#if activeTab === 'threads'}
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
          </div>
        {/if}
      </div>
      <div class="header-actions">
        <button 
          class="join-btn" 
          class:joined={isSubscribed}
          class:loading={subscriptionLoading}
          on:click={toggleSubscription}
          disabled={subscriptionLoading}
        >
          {#if subscriptionLoading}
            ...
          {:else if isSubscribed}
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <polyline points="20,6 9,17 4,12"></polyline>
            </svg>
            Joined
          {:else}
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <line x1="12" y1="5" x2="12" y2="19"></line>
              <line x1="5" y1="12" x2="19" y2="12"></line>
            </svg>
            Join
          {/if}
        </button>
        {#if activeTab === 'threads'}
          <button class="search-btn" on:click={toggleSearch} title="Search threads">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <circle cx="11" cy="11" r="8"/>
              <path d="M21 21l-4.35-4.35"/>
            </svg>
          </button>
        {/if}
      </div>
    </div>
    {#if board}
      <div class="board-meta">
        <p class="board-desc">{board.description}</p>
        <span class="member-count">{board.member_count || 0} members</span>
      </div>
    {/if}
    
    <!-- Tab Navigation -->
    <div class="tab-nav">
      <button 
        class="tab-btn" 
        class:active={activeTab === 'threads'}
        on:click={() => switchTab('threads')}
      >
        Threads
      </button>
      <button 
        class="tab-btn" 
        class:active={activeTab === 'members'}
        on:click={() => switchTab('members')}
      >
        Members
      </button>
      {#if isCreator}
        <button 
          class="tab-btn" 
          class:active={activeTab === 'settings'}
          on:click={() => switchTab('settings')}
        >
          Settings
        </button>
      {/if}
    </div>
    
    {#if showSearch && activeTab === 'threads'}
      <div class="search-bar">
        <div class="search-box">
          <svg class="search-icon" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <circle cx="11" cy="11" r="8"></circle>
            <path d="m21 21-4.35-4.35"></path>
          </svg>
          <input 
            type="text" 
            placeholder="Search threads..." 
            bind:value={searchQuery}
            on:keydown={(e) => e.key === 'Enter' && handleSearch()}
            class="search-input"
          />
        </div>
        <button class="search-action" on:click={handleSearch}>Search</button>
        {#if searchQuery}
          <button class="search-clear" on:click={clearSearch}>Clear</button>
        {/if}
      </div>
    {/if}
  </div>
  
  {#if activeTab === 'threads'}
    {#if loading}
      <div class="loading">
        <span>Loading threads...</span>
      </div>
    {:else}
      <ThreadList 
        {threads} 
        showStats={false} 
        isModerator={isModerator} 
        boardId={board?.id}
        onThreadUpdate={() => loadThreads(activeFilter)}
      />
      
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
  {:else if activeTab === 'members'}
    <div class="members-tab">
      {#if membersLoading}
        <div class="loading">
          <span>Loading members...</span>
        </div>
      {:else if members.length === 0}
        <div class="empty-members">
          <p>No members yet</p>
          <span>Be the first to join this community!</span>
        </div>
      {:else}
        <div class="members-list">
          <div class="members-header">
            <span class="member-col name-col">Member</span>
            <span class="member-col status-col">Status</span>
            <span class="member-col date-col">Joined</span>
            {#if isModerator}
              <span class="member-col actions-col">Actions</span>
            {/if}
          </div>
          {#each members as member}
            <div class="member-row" class:is-moderator={member.role === 'moderator'}>
              <div class="member-col name-col">
                <a href="/u/{member.username}" class="member-name">
                  @{member.username}
                  {#if member.role === 'moderator'}
                    <span class="mod-badge">MOD</span>
                  {/if}
                </a>
              </div>
              <div class="member-col status-col">
                {#if isModerator && member.user_id !== board?.creator_id}
                  <select 
                    class="role-select"
                    value={member.role}
                    disabled={roleChanging === member.user_id}
                    on:change={(e) => changeMemberRole(member.user_id, e.target.value)}
                  >
                    <option value="member">Member</option>
                    <option value="moderator">Moderator</option>
                  </select>
                {:else}
                  <span class="role-badge" class:mod={member.role === 'moderator'}>
                    {member.role === 'moderator' ? 'Moderator' : 'Member'}
                    {#if member.user_id === board?.creator_id}
                      <span class="creator-tag">(Creator)</span>
                    {/if}
                  </span>
                {/if}
              </div>
              <div class="member-col date-col">
                <span class="join-date">{new Date(member.joined_at).toLocaleDateString()}</span>
              </div>
              {#if isModerator}
                <div class="member-col actions-col">
                  {#if member.user_id !== board?.creator_id}
                    <button 
                      type="button"
                      class="remove-member-btn"
                      disabled={removingMemberId === member.user_id}
                      on:click={() => removeMember(member.user_id)}
                      title="Remove from board"
                    >
                      {removingMemberId === member.user_id ? '…' : 'Remove'}
                    </button>
                  {:else}
                    <span class="no-action">—</span>
                  {/if}
                </div>
              {/if}
            </div>
          {/each}
        </div>
      {/if}
    </div>
  {:else if activeTab === 'settings'}
    <div class="settings-tab">
      {#if !isCreator}
        <div class="access-denied">
          <p>Only the board creator can access settings.</p>
        </div>
      {:else}
        <div class="settings-form">
          <div class="settings-section">
            <h2>Board Information</h2>
            
            <div class="field">
              <label for="settings-description">Description</label>
              <textarea 
                id="settings-description"
                bind:value={settingsDescription}
                placeholder="Describe what this board is about..."
                rows="4"
                disabled={settingsSaving || settingsDeleting}
              ></textarea>
            </div>
            
            <div class="field checkbox-field">
              <label>
                <input 
                  type="checkbox" 
                  bind:checked={settingsIsSensitive}
                  disabled={settingsSaving || settingsDeleting}
                />
                Sensitive content (posts require moderator approval)
              </label>
            </div>
            
            <div class="settings-actions">
              <button 
                class="save-btn"
                on:click={saveSettings}
                disabled={settingsSaving || settingsDeleting}
              >
                {settingsSaving ? 'Saving...' : 'Save Settings'}
              </button>
            </div>
          </div>
          
          <div class="settings-section danger-zone">
            <h2>Danger Zone</h2>
            <p class="danger-warning">
              Deleting this board will permanently remove all threads, posts, and member subscriptions. This action cannot be undone.
            </p>
            <button 
              class="delete-btn"
              on:click={deleteBoard}
              disabled={settingsSaving || settingsDeleting}
            >
              {settingsDeleting ? 'Deleting...' : 'Delete Board'}
            </button>
          </div>
        </div>
      {/if}
    </div>
  {/if}
</div>

<style>
  .board-page {
    min-height: 100%;
  }

  .board-header {
    padding: 20px;
    border-bottom: 1px solid var(--border-color);
  }

  .header-top {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 16px;
  }

  .title-filters {
    display: flex;
    align-items: center;
    gap: 16px;
    flex-wrap: wrap;
  }

  .board-header h1 {
    font-size: 24px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0;
  }

  .header-actions {
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .join-btn {
    display: flex;
    align-items: center;
    gap: 6px;
    background: transparent;
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    padding: 8px 16px;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    transition: all 0.2s;
  }

  .join-btn:hover {
    border-color: var(--accent-color);
    color: var(--accent-color);
  }

  .join-btn.joined {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    border-color: var(--btn-bg, #fff);
  }

  .join-btn.joined:hover {
    background: #ef4444;
    border-color: #ef4444;
    color: #fff;
  }

  .join-btn.loading {
    opacity: 0.6;
    cursor: wait;
  }

  .join-btn:disabled {
    cursor: wait;
  }

  .join-btn svg {
    flex-shrink: 0;
  }

  .inline-filters {
    display: flex;
    align-items: center;
    gap: 4px;
  }

  .filter-link {
    background: none;
    border: none;
    padding: 4px 12px;
    color: var(--text-secondary);
    font-size: 14px;
    font-weight: 500;
    cursor: pointer;
    transition: color 0.2s;
  }

  .filter-link:hover {
    color: var(--text-primary);
  }

  .filter-link.active {
    color: var(--text-primary);
    font-weight: 600;
    text-decoration: underline;
    text-underline-offset: 4px;
  }

  .search-btn {
    background: none;
    border: 1px solid var(--border-color);
    padding: 8px;
    cursor: pointer;
    color: var(--text-secondary);
    display: flex;
    align-items: center;
    justify-content: center;
    transition: all 0.2s;
  }

  .search-btn:hover {
    color: var(--text-primary);
    border-color: var(--text-primary);
  }

  .search-btn svg {
    width: 18px;
    height: 18px;
  }

  .board-meta {
    display: flex;
    align-items: center;
    gap: 12px;
    margin-top: 8px;
    flex-wrap: wrap;
  }

  .board-desc {
    color: var(--text-secondary);
    font-size: 14px;
    margin: 0;
  }

  .member-count {
    color: var(--accent-color);
    font-size: 13px;
    font-weight: 500;
  }

  .member-count::before {
    content: '·';
    margin-right: 12px;
    color: var(--text-secondary);
  }

  .search-bar {
    display: flex;
    gap: 8px;
    margin-top: 16px;
    align-items: center;
  }

  .search-box {
    position: relative;
    flex: 1;
  }

  .search-icon {
    position: absolute;
    left: 12px;
    top: 50%;
    transform: translateY(-50%);
    color: var(--text-secondary);
    pointer-events: none;
    z-index: 1;
  }

  .search-input {
    width: 100%;
    padding: 10px 12px 10px 38px;
    border: 1px solid var(--border-color);
    background: var(--bg-primary);
    color: var(--text-primary);
    font-size: 14px;
    outline: none;
    transition: border-color 0.2s;
  }

  .search-input::placeholder {
    color: var(--text-secondary);
  }

  .search-input:focus {
    border-color: var(--text-primary);
  }

  .search-action, .search-clear {
    padding: 10px 16px;
    border: 1px solid var(--border-color);
    background: var(--bg-primary);
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 500;
    cursor: pointer;
    transition: all 0.2s;
  }

  .search-action:hover {
    background: var(--text-primary);
    color: var(--bg-primary);
  }

  .search-clear {
    color: var(--text-secondary);
  }

  .search-clear:hover {
    background: var(--bg-hover);
  }

  /* Tab Navigation */
  .tab-nav {
    display: flex;
    gap: 4px;
    margin-top: 16px;
    border-bottom: 1px solid var(--border-color);
    padding-bottom: 0;
  }

  .tab-btn {
    display: flex;
    align-items: center;
    padding: 12px 20px;
    background: none;
    border: none;
    border-bottom: 2px solid transparent;
    color: var(--text-secondary);
    font-size: 14px;
    font-weight: 500;
    cursor: pointer;
    transition: all 0.2s;
    margin-bottom: -1px;
  }

  .tab-btn:hover {
    color: var(--text-primary);
  }

  .tab-btn.active {
    color: var(--text-primary);
    border-bottom-color: var(--accent-color);
  }

  /* Members Tab */
  .members-tab {
    padding: 0;
  }

  .empty-members {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  .empty-members p {
    font-size: 18px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .empty-members span {
    font-size: 14px;
  }

  .members-list {
    display: flex;
    flex-direction: column;
  }

  .members-header {
    display: flex;
    align-items: center;
    padding: 12px 20px;
    background: var(--bg-secondary);
    border-bottom: 1px solid var(--border-color);
    font-size: 12px;
    font-weight: 600;
    color: var(--text-secondary);
    text-transform: uppercase;
    letter-spacing: 0.5px;
  }

  .member-row {
    display: flex;
    align-items: center;
    padding: 14px 20px;
    border-bottom: 1px solid var(--border-color);
    transition: background 0.2s;
  }

  .member-row:hover {
    background: var(--bg-hover);
  }

  .member-row.is-moderator {
    background: rgba(var(--accent-rgb, 59, 130, 246), 0.05);
  }

  .member-col {
    display: flex;
    align-items: center;
  }

  .name-col {
    flex: 2;
    gap: 12px;
    min-width: 0;
  }

  .status-col {
    flex: 1;
    justify-content: center;
  }

  .date-col {
    flex: 1;
    justify-content: flex-end;
  }

  .actions-col {
    flex: 0 0 90px;
    justify-content: flex-end;
  }

  .remove-member-btn {
    padding: 6px 12px;
    font-size: 12px;
    font-weight: 500;
    background: transparent;
    border: 1px solid var(--border-color);
    color: var(--text-secondary);
    cursor: pointer;
    transition: all 0.2s;
  }

  .remove-member-btn:hover:not(:disabled) {
    border-color: #ef4444;
    color: #ef4444;
  }

  .remove-member-btn:disabled {
    opacity: 0.5;
    cursor: wait;
  }

  .no-action {
    color: var(--text-secondary);
    font-size: 13px;
  }

  .member-name {
    display: flex;
    align-items: center;
    gap: 8px;
    font-weight: 600;
    font-size: 14px;
    color: var(--text-primary);
    text-decoration: none;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .member-name:hover {
    text-decoration: underline;
  }

  .mod-badge {
    background: var(--accent-color);
    color: #fff;
    font-size: 10px;
    font-weight: 700;
    padding: 2px 6px;
    border-radius: 4px;
    text-transform: uppercase;
    letter-spacing: 0.5px;
  }

  .role-select {
    padding: 8px 12px;
    border: 1px solid var(--border-color);
    border-radius: 6px;
    background: var(--bg-primary);
    color: var(--text-primary);
    font-size: 13px;
    cursor: pointer;
    transition: border-color 0.2s;
  }

  .role-select:hover:not(:disabled) {
    border-color: var(--text-primary);
  }

  .role-select:disabled {
    opacity: 0.6;
    cursor: wait;
  }

  .role-badge {
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 6px 12px;
    background: var(--bg-secondary);
    border-radius: 6px;
    font-size: 13px;
    color: var(--text-secondary);
  }

  .role-badge.mod {
    background: rgba(var(--accent-rgb, 59, 130, 246), 0.15);
    color: var(--accent-color);
  }

  .creator-tag {
    font-size: 11px;
    opacity: 0.7;
  }

  .join-date {
    font-size: 13px;
    color: var(--text-secondary);
  }

  .loading {
    display: flex;
    justify-content: center;
    align-items: center;
    padding: 48px 20px;
    color: var(--text-secondary);
    font-size: 14px;
  }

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

  /* Settings Tab */
  .settings-tab {
    padding: 0;
  }

  .access-denied {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  .settings-form {
    display: flex;
    flex-direction: column;
    gap: 32px;
  }

  .settings-section {
    padding: 24px 20px;
    border-bottom: 1px solid var(--border-color);
  }

  .settings-section:last-child {
    border-bottom: none;
  }

  .settings-section h2 {
    font-size: 18px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0 0 20px 0;
  }

  .settings-section .field {
    display: flex;
    flex-direction: column;
    gap: 8px;
    margin-bottom: 20px;
  }

  .settings-section .field:last-child {
    margin-bottom: 0;
  }

  .settings-section label {
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
  }

  .settings-section textarea {
    padding: 10px 12px;
    font-size: 14px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    border-radius: 6px;
    outline: none;
    transition: border-color 0.2s;
    font-family: inherit;
    resize: vertical;
  }

  .settings-section textarea:focus {
    border-color: var(--accent-color);
  }

  .settings-section textarea:disabled {
    opacity: 0.6;
    cursor: not-allowed;
  }

  .settings-section .checkbox-field label {
    display: flex;
    align-items: center;
    gap: 10px;
    font-weight: 500;
    cursor: pointer;
  }

  .settings-section .checkbox-field input[type='checkbox'] {
    width: 18px;
    height: 18px;
    cursor: pointer;
  }

  .settings-section .checkbox-field input[type='checkbox']:disabled {
    cursor: not-allowed;
  }

  .settings-actions {
    display: flex;
    gap: 12px;
    margin-top: 24px;
  }

  .save-btn {
    padding: 10px 20px;
    font-size: 14px;
    font-weight: 600;
    background: var(--accent-color);
    color: #fff;
    border: none;
    border-radius: 6px;
    cursor: pointer;
    transition: opacity 0.2s;
  }

  .save-btn:hover:not(:disabled) {
    opacity: 0.9;
  }

  .save-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .danger-zone {
    background: rgba(239, 68, 68, 0.05);
    border: 1px solid rgba(239, 68, 68, 0.2);
    border-radius: 8px;
    margin: 0 20px;
  }

  .danger-zone h2 {
    color: #ef4444;
  }

  .danger-warning {
    color: var(--text-secondary);
    font-size: 14px;
    margin: 0 0 20px 0;
    line-height: 1.5;
  }

  .delete-btn {
    padding: 10px 20px;
    font-size: 14px;
    font-weight: 600;
    background: #ef4444;
    color: #fff;
    border: none;
    border-radius: 6px;
    cursor: pointer;
    transition: opacity 0.2s;
  }

  .delete-btn:hover:not(:disabled) {
    opacity: 0.9;
  }

  .delete-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  /* Responsive */
  @media (max-width: 768px) {
    .board-header {
      padding: 16px;
    }

    .header-top {
      flex-wrap: wrap;
    }

    .title-filters {
      gap: 12px;
    }

    .board-header h1 {
      font-size: 20px;
    }

    .inline-filters {
      gap: 2px;
    }

    .filter-link {
      padding: 4px 8px;
      font-size: 13px;
    }

    .header-actions {
      gap: 6px;
    }

    .join-btn {
      padding: 6px 12px;
      font-size: 13px;
    }

    .join-btn svg {
      width: 12px;
      height: 12px;
    }

    .board-desc {
      font-size: 13px;
    }

    .member-count {
      font-size: 12px;
    }

    .tab-nav {
      margin-top: 12px;
    }

    .tab-btn {
      padding: 10px 16px;
      font-size: 13px;
    }

    .members-header {
      padding: 10px 16px;
      font-size: 11px;
    }

    .member-row {
      padding: 12px 16px;
    }

    .member-name {
      font-size: 13px;
    }

    .mod-badge {
      font-size: 9px;
      padding: 2px 4px;
    }

    .role-select {
      padding: 6px 10px;
      font-size: 12px;
    }

    .role-badge {
      padding: 4px 10px;
      font-size: 12px;
    }

    .join-date {
      font-size: 12px;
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
    .board-header {
      padding: 12px;
    }

    .board-header h1 {
      font-size: 18px;
    }

    .title-filters {
      width: 100%;
    }

    .inline-filters {
      width: 100%;
      justify-content: flex-start;
    }

    .filter-link {
      padding: 4px 6px;
      font-size: 12px;
    }

    .header-actions {
      width: 100%;
      justify-content: flex-end;
      margin-top: 8px;
    }

    .join-btn {
      padding: 6px 10px;
      font-size: 12px;
      gap: 4px;
    }

    .search-btn {
      padding: 6px;
    }

    .search-btn svg {
      width: 16px;
      height: 16px;
    }

    .board-meta {
      flex-direction: column;
      align-items: flex-start;
      gap: 4px;
    }

    .member-count::before {
      content: '';
      margin-right: 0;
    }

    .search-bar {
      flex-wrap: wrap;
    }

    .search-box {
      width: 100%;
    }

    .search-input {
      width: 100%;
    }

    .tab-nav {
      margin-top: 10px;
    }

    .tab-btn {
      flex: 1;
      justify-content: center;
      padding: 8px 12px;
      font-size: 12px;
    }

    .members-header {
      display: none;
    }

    .member-row {
      flex-wrap: wrap;
      gap: 8px;
      padding: 12px;
    }

    .name-col {
      flex: 1;
      min-width: 60%;
    }

    .status-col {
      flex: none;
      order: 3;
      width: 100%;
      justify-content: flex-start;
      margin-top: 4px;
    }

    .date-col {
      flex: none;
      order: 2;
    }

    .actions-col {
      flex: none;
      order: 4;
      width: 100%;
      justify-content: flex-start;
      margin-top: 4px;
    }

    .member-name {
      font-size: 12px;
      gap: 6px;
    }

    .role-select {
      width: 100%;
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
