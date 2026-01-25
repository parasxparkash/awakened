<script>
  import { theme, messagesOpen, auth, isAuthenticated, currentUser, remainingPosts, POST_LIMIT, notificationsOpen, unreadCount, notificationStore, activeConversation } from '$lib/stores';
  import { supabase } from '$lib/supabase';
  import { DEFAULT_BOARDS, DEFAULT_TAGS, getTagColor, STORAGE_KEYS, BASE_VISITOR_COUNT } from '$lib/constants';
  import { formatMemberCount, formatTimeAgo } from '$lib/utils';
  import MessagesModal from '$components/MessagesModal.svelte';
  import NotificationPanel from '$components/NotificationPanel.svelte';
  import ChatView from '$components/ChatView.svelte';
  import { onMount, onDestroy } from 'svelte';
  import { goto } from '$app/navigation';

  // Online presence tracking
  let onlineUsers = 0;
  let totalVisitors = 0;
  let presenceChannel = null;

  export let data;

  // Mobile menu state
  let mobileMenuOpen = false;
  let leftSidebarOpen = false;
  let rightSidebarOpen = false;

  // Collapsible sections state (Profile always expanded, others collapsed by default)
  let messagesExpanded = false;
  let notificationsExpanded = false;
  let boardExpanded = false;

  // User subscriptions
  let userSubscriptions = new Set();
  let loadingSubscription = null; // Track which board is being toggled

  // User's created board and updates
  let userBoard = null;
  let boardUpdates = [];
  let loadingBoard = false;

  $: boards = data.boards?.length > 0 ? data.boards : DEFAULT_BOARDS;
  $: tags = data.tags?.length > 0 ? data.tags : DEFAULT_TAGS;

  // Board search in sidebar
  let boardSearch = '';
  $: filteredBoards = boards.filter(b => 
    b.slug.toLowerCase().includes(boardSearch.toLowerCase()) ||
    (b.description && b.description.toLowerCase().includes(boardSearch.toLowerCase()))
  );
  $: displayedBoards = filteredBoards.slice(0, 5);
  $: hasMoreBoards = filteredBoards.length > 5;

  // Load user's subscriptions
  const loadSubscriptions = async () => {
    if (!$currentUser?.id) {
      userSubscriptions = new Set();
      return;
    }
    
    const { data: subs } = await supabase
      .from('board_subscriptions')
      .select('board_id')
      .eq('user_id', $currentUser.id);
    
    userSubscriptions = new Set((subs || []).map(s => s.board_id));
  };

  // Check if user is subscribed to a board
  const isSubscribed = (boardId) => userSubscriptions.has(boardId);

  // Toggle subscription
  const toggleSubscription = async (board, event) => {
    event.preventDefault();
    event.stopPropagation();
    
    if (!$isAuthenticated || !$currentUser?.id) {
      goto('/auth/login');
      return;
    }

    loadingSubscription = board.id;
    
    try {
      if (isSubscribed(board.id)) {
        // Unsubscribe
        await supabase.rpc('unsubscribe_from_board', { 
          uid: $currentUser.id, 
          bid: board.id 
        });
        userSubscriptions.delete(board.id);
        board.member_count = Math.max(0, (board.member_count || 1) - 1);
      } else {
        // Subscribe
        await supabase.rpc('subscribe_to_board', { 
          uid: $currentUser.id, 
          bid: board.id 
        });
        userSubscriptions.add(board.id);
        board.member_count = (board.member_count || 0) + 1;
      }
      // Trigger reactivity
      userSubscriptions = userSubscriptions;
      boards = boards;
    } catch (err) {
      console.error('Subscription error:', err);
    }
    
    loadingSubscription = null;
  };

  // Load user's created board and updates
  const loadUserBoard = async () => {
    if (!$isAuthenticated || !$currentUser?.id) {
      userBoard = null;
      boardUpdates = [];
      return;
    }

    loadingBoard = true;
    try {
      // Get board created by user
      const { data: board } = await supabase
        .from('boards')
        .select('*')
        .eq('creator_id', $currentUser.id)
        .single();

      if (board) {
        userBoard = board;
        await loadBoardUpdates(board.id);
      } else {
        userBoard = null;
        boardUpdates = [];
      }
    } catch (err) {
      // User hasn't created a board yet
      userBoard = null;
      boardUpdates = [];
    } finally {
      loadingBoard = false;
    }
  };

  // Load board updates (recent threads, new members)
  const loadBoardUpdates = async (boardId) => {
    if (!boardId) return;

    try {
      // Get recent threads (last 5)
      const { data: recentThreads } = await supabase
        .from('threads')
        .select('id, title, created_at')
        .eq('board_id', boardId)
        .order('created_at', { ascending: false })
        .limit(5);

      // Get recent members (last 5) - simplified query
      const { data: recentMembersData } = await supabase
        .from('board_subscriptions')
        .select('created_at, user_id')
        .eq('board_id', boardId)
        .order('created_at', { ascending: false })
        .limit(5);

      // Get usernames for recent members
      let recentMembers = [];
      const userIds = (recentMembersData || []).map(m => m.user_id);
      if (userIds.length > 0) {
        const { data: users } = await supabase
          .from('users')
          .select('id, username')
          .in('id', userIds);
        
        const userMap = new Map((users || []).map(u => [u.id, u.username]));
        recentMembers = (recentMembersData || []).map(m => ({
          created_at: m.created_at,
          username: userMap.get(m.user_id) || 'user'
        }));
      }

      boardUpdates = [
        ...(recentThreads || []).map(t => ({
          type: 'thread',
          id: t.id,
          title: t.title,
          created_at: t.created_at,
          text: `New thread: ${t.title}`
        })),
        ...(recentMembers || []).map(m => ({
          type: 'member',
          id: m.created_at,
          username: m.username,
          created_at: m.created_at,
          text: `@${m.username} joined`
        }))
      ]
      .sort((a, b) => new Date(b.created_at) - new Date(a.created_at))
      .slice(0, 5);
    } catch (err) {
      console.error('Error loading board updates:', err);
      boardUpdates = [];
    }
  };

  // Load board when user changes
  $: if ($isAuthenticated && $currentUser?.id) {
    loadUserBoard();
  } else {
    userBoard = null;
    boardUpdates = [];
  }

  const handleLogout = async () => {
    await auth.logout();
    userSubscriptions = new Set();
    goto('/');
  };

  const toggleMobileMenu = () => mobileMenuOpen = !mobileMenuOpen;
  const toggleLeftSidebar = () => { leftSidebarOpen = !leftSidebarOpen; rightSidebarOpen = false; };
  const toggleRightSidebar = () => { rightSidebarOpen = !rightSidebarOpen; leftSidebarOpen = false; };
  const closeSidebars = () => { leftSidebarOpen = false; rightSidebarOpen = false; mobileMenuOpen = false; };
  const toggleNotifications = () => notificationsExpanded = !notificationsExpanded;
  const toggleBoard = () => boardExpanded = !boardExpanded;

  // Get or create persistent presence ID (survives page reloads)
  const getPresenceId = () => {
    let presenceId = localStorage.getItem(STORAGE_KEYS.PRESENCE_ID);
    if (!presenceId) {
      presenceId = crypto.randomUUID();
      localStorage.setItem(STORAGE_KEYS.PRESENCE_ID, presenceId);
    }
    return presenceId;
  };

  // Single onMount - initialize auth and load theme
  onMount(() => {
    const savedTheme = localStorage.getItem(STORAGE_KEYS.THEME);
    if (savedTheme) theme.set(savedTheme);
    auth.init();
    
    // Initialize presence tracking for online users
    initPresence();
    
    // Track visitor (increment total visitors in localStorage for demo)
    trackVisitor();
  });

  onDestroy(() => {
    // Clean up presence channel on unmount
    if (presenceChannel) {
      supabase.removeChannel(presenceChannel);
    }
  });

  // Initialize Supabase Realtime Presence for online users
  const initPresence = async () => {
    // Use persistent presence ID for accurate online user count
    const presenceId = getPresenceId();
    
    presenceChannel = supabase.channel('online-users', {
      config: {
        presence: {
          key: presenceId,
        },
      },
    });

    // Subscribe to presence changes
    presenceChannel
      .on('presence', { event: 'sync' }, () => {
        const state = presenceChannel.presenceState();
        onlineUsers = Object.keys(state).length;
      })
      .on('presence', { event: 'join' }, () => {
        onlineUsers = Object.keys(presenceChannel.presenceState()).length;
      })
      .on('presence', { event: 'leave' }, () => {
        onlineUsers = Object.keys(presenceChannel.presenceState()).length;
      })
      .subscribe(async (status) => {
        if (status === 'SUBSCRIBED') {
          // Track this user as online
          await presenceChannel.track({
            online_at: new Date().toISOString(),
            user_type: $isAuthenticated ? 'member' : 'guest'
          });
        }
      });
  };

  // Track total visitors (using localStorage for demo, could be server-side)
  const trackVisitor = () => {
    const storedCount = localStorage.getItem(STORAGE_KEYS.VISITOR_COUNT);
    const lastVisitDate = localStorage.getItem(STORAGE_KEYS.LAST_VISIT);
    const today = new Date().toDateString();
    
    if (storedCount) {
      totalVisitors = parseInt(storedCount, 10);
    } else {
      totalVisitors = BASE_VISITOR_COUNT;
    }
    
    // Only increment if this is a new session (different day or first visit)
    if (lastVisitDate !== today) {
      totalVisitors += 1;
      localStorage.setItem(STORAGE_KEYS.VISITOR_COUNT, totalVisitors.toString());
      localStorage.setItem(STORAGE_KEYS.LAST_VISIT, today);
    }
  };

  // Format large numbers with commas
  const formatNumber = (num) => {
    return num.toLocaleString();
  };

  // Load notification count and subscriptions when user is authenticated
  $: if ($isAuthenticated && $currentUser?.id) {
    notificationStore.loadCount($currentUser.id);
    loadSubscriptions();
  }

  // Save theme preference when it changes
  $: if (typeof localStorage !== 'undefined') {
    localStorage.setItem(STORAGE_KEYS.THEME, $theme);
  }
</script>

<div class="app" class:light={$theme === 'light'} class:dark={$theme === 'dark'}>
  <!-- Header -->
  <header class="header">
    <div class="header-content">
      <a href="/" class="logo">AWAKEND</a>
      <nav class="nav">
        {#if $isAuthenticated && $currentUser?.is_moderator}
          <a href="/mod" class="mod-link">Mod Panel</a>
        {/if}
      </nav>
      <div class="header-right">
        <a href="/" class="nav-link">Home</a>
        <a href="/boards" class="nav-link">Boards</a>
        {#if $isAuthenticated}
          <span class="user-badge">@{$currentUser?.username}</span>
        {/if}
        <button class="theme-toggle" on:click={() => theme.toggle()} title="Toggle theme">
          {#if $theme === 'dark'}
            <!-- Moon icon for dark theme -->
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
              <path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"></path>
            </svg>
          {:else}
            <!-- Sun icon for light theme -->
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
              <circle cx="12" cy="12" r="5"></circle>
              <line x1="12" y1="1" x2="12" y2="3"></line>
              <line x1="12" y1="21" x2="12" y2="23"></line>
              <line x1="4.22" y1="4.22" x2="5.64" y2="5.64"></line>
              <line x1="18.36" y1="18.36" x2="19.78" y2="19.78"></line>
              <line x1="1" y1="12" x2="3" y2="12"></line>
              <line x1="21" y1="12" x2="23" y2="12"></line>
              <line x1="4.22" y1="19.78" x2="5.64" y2="18.36"></line>
              <line x1="18.36" y1="5.64" x2="19.78" y2="4.22"></line>
            </svg>
          {/if}
        </button>
        {#if $isAuthenticated}
          <button class="logout-btn" on:click={handleLogout}>Logout</button>
        {:else}
          <a href="/auth/login" class="auth-link">Sign In</a>
        {/if}
      </div>
    </div>
  </header>

  <!-- Main Layout -->
  <div class="layout">
    <!-- Left Sidebar: Trending & Boards -->
    <aside class="sidebar left" class:open={leftSidebarOpen}>
      <div class="sidebar-header mobile-only">
        <h2>Menu</h2>
        <button class="close-sidebar-btn" on:click={closeSidebars} aria-label="Close menu">×</button>
      </div>
      
      <div class="sidebar-section">
        <h3 class="section-title">Trending</h3>
        <div class="trending-list">
          {#each tags as tag, i}
            <a href={`/tag/${tag.name}`} class="trending-tag" style="--tag-bg: {getTagColor(i)}" on:click={closeSidebars}>
              #{tag.name}
            </a>
          {/each}
        </div>
      </div>
      
      <div class="sidebar-section">
        <div class="section-header">
          <h3 class="section-title">Boards</h3>
          <div class="board-search">
            <svg class="search-icon" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <circle cx="11" cy="11" r="8"></circle>
              <path d="m21 21-4.35-4.35"></path>
            </svg>
            <input 
              type="text" 
              placeholder="Search..." 
              bind:value={boardSearch}
              class="search-input"
            />
          </div>
        </div>
        <ul class="list">
          {#each displayedBoards as b}
            <li class="list-item">
              <div class="board-row">
                <a href={`/b/${b.slug}`} class="board-link" on:click={closeSidebars}>/{b.slug}/</a>
                <button 
                  class="join-btn" 
                  class:joined={isSubscribed(b.id)}
                  class:loading={loadingSubscription === b.id}
                  on:click={(e) => toggleSubscription(b, e)}
                  disabled={loadingSubscription === b.id}
                  title={isSubscribed(b.id) ? 'Leave board' : 'Join board'}
                >
                  {#if loadingSubscription === b.id}
                    ...
                  {:else if isSubscribed(b.id)}
                    Joined
                  {:else}
                    Join
                  {/if}
                </button>
              </div>
              <div class="board-meta">
                <span class="board-desc">{b.description}</span>
                <span class="member-count">{formatMemberCount(b.member_count)} members</span>
              </div>
            </li>
          {:else}
            <li class="list-item empty-search">
              <span>No boards found</span>
            </li>
          {/each}
        </ul>
        {#if hasMoreBoards || boards.length > 5}
          <a href="/boards" class="more-btn" on:click={closeSidebars}>
            <span>View All Boards</span>
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <path d="m9 18 6-6-6-6"></path>
            </svg>
          </a>
        {/if}
        {#if $isAuthenticated}
          <a href="/boards/create" class="create-board-btn" on:click={closeSidebars}>
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <line x1="12" y1="5" x2="12" y2="19"></line>
              <line x1="5" y1="12" x2="19" y2="12"></line>
            </svg>
            <span>Create Board</span>
          </a>
        {/if}
      </div>
    </aside>

    <!-- Main Content -->
    <main class="main">
      {#if $activeConversation}
        <ChatView />
      {:else}
        <slot />
      {/if}
    </main>

    <!-- Right Sidebar: Profile, Messages, Boards & Notifications -->
    <aside class="sidebar right" class:open={rightSidebarOpen}>
      <div class="sidebar-header mobile-only">
        <h2>Menu</h2>
        <button class="close-sidebar-btn" on:click={closeSidebars} aria-label="Close menu">×</button>
      </div>
      
      <!-- Profile Section (Always visible, not collapsible) -->
      <div class="sidebar-section">
        <h3 class="section-title">Profile</h3>
        <div class="section-content">
          {#if $isAuthenticated && $currentUser}
            <a href="/profile" class="profile-card-link" on:click={closeSidebars}>
              <div class="profile-card">
                <div class="profile-info">
                  <span class="profile-name">@{$currentUser.username}</span>
                  {#if $currentUser.is_moderator}
                    <span class="mod-tag">Moderator</span>
                  {/if}
                </div>
              </div>
            </a>
            <div class="post-limit-display">
              <span class="limit-label">Daily Post Limit</span>
              <span class="limit-count">{$currentUser.post_count} / {POST_LIMIT}</span>
            </div>
          {:else}
            <div class="auth-prompt">
              <p>Sign in to post and participate in the board</p>
              <a href="/auth/login" class="auth-btn" on:click={closeSidebars}>Sign In / Sign Up</a>
            </div>
          {/if}
        </div>
      </div>
      
      <!-- Messages Section -->
      <div class="sidebar-section collapsible-section messages-section">
        <button class="section-header-btn" on:click={() => messagesExpanded = !messagesExpanded}>
          <h3 class="section-title">Messages</h3>
          <svg class="collapse-icon" class:expanded={messagesExpanded} width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <polyline points="6 9 12 15 18 9"></polyline>
          </svg>
        </button>
        {#if messagesExpanded}
          <div class="section-content">
            {#if $isAuthenticated}
              <MessagesModal inline={true} />
            {:else}
              <div class="auth-prompt">
                <p>Sign in to send and receive messages</p>
                <a href="/auth/login" class="auth-btn" on:click={closeSidebars}>Sign In / Sign Up</a>
              </div>
            {/if}
          </div>
        {/if}
      </div>
      
      <!-- Notifications Section (shown for all users) -->
      <div class="sidebar-section collapsible-section">
        <button class="section-header-btn" on:click={() => notificationsExpanded = !notificationsExpanded}>
          <h3 class="section-title">
            Notifications
            {#if $isAuthenticated && $unreadCount > 0}
              <span class="notification-count-badge">{$unreadCount > 99 ? '99+' : $unreadCount}</span>
            {/if}
          </h3>
          <svg class="collapse-icon" class:expanded={notificationsExpanded} width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <polyline points="6 9 12 15 18 9"></polyline>
          </svg>
        </button>
        {#if notificationsExpanded}
          <div class="section-content">
            {#if $isAuthenticated}
              <NotificationPanel inline={true} />
            {:else}
              <div class="auth-prompt">
                <p>Sign in to receive notifications</p>
                <a href="/auth/login" class="auth-btn" on:click={closeSidebars}>Sign In / Sign Up</a>
              </div>
            {/if}
          </div>
        {/if}
      </div>
      
      <!-- Board Section (shown for all users, but only shows content if user has created a board) -->
      <div class="sidebar-section collapsible-section board-section">
        <button class="section-header-btn" on:click={() => boardExpanded = !boardExpanded}>
          <h3 class="section-title">My Board</h3>
          <svg class="collapse-icon" class:expanded={boardExpanded} width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <polyline points="6 9 12 15 18 9"></polyline>
          </svg>
        </button>
        {#if boardExpanded}
          <div class="section-content">
            {#if $isAuthenticated && $currentUser && userBoard}
              <div class="board-info">
                <a href={`/b/${userBoard.slug}`} class="board-link" on:click={closeSidebars}>
                  <span class="board-name">/{userBoard.slug}/</span>
                  <span class="board-meta-text">{formatMemberCount(userBoard.member_count)} members</span>
                </a>
              </div>
              {#if boardUpdates.length > 0}
                <div class="board-updates">
                  <h4 class="updates-title">Recent Activity</h4>
                  <ul class="updates-list">
                    {#each boardUpdates as update}
                      <li class="update-item">
                        {#if update.type === 'thread'}
                          <a href={`/t/${update.id}`} class="update-link" on:click={closeSidebars}>
                            <span class="update-text">{update.text}</span>
                            <span class="update-time">{formatTimeAgo(update.created_at)}</span>
                          </a>
                        {:else}
                          <div class="update-link">
                            <span class="update-text">{update.text}</span>
                            <span class="update-time">{formatTimeAgo(update.created_at)}</span>
                          </div>
                        {/if}
                      </li>
                    {/each}
                  </ul>
                </div>
              {:else if !loadingBoard}
                <div class="no-updates">
                  <span class="no-updates-text">No recent activity</span>
                </div>
              {/if}
            {:else}
              <div class="auth-prompt">
                <p>Sign in to create and manage your board</p>
                <a href="/auth/login" class="auth-btn" on:click={closeSidebars}>Sign In / Sign Up</a>
              </div>
            {/if}
          </div>
        {/if}
      </div>
    </aside>
  </div>

  <!-- Footer -->
  <footer class="footer">
    <div class="footer-inner">
      <span class="stat-online"><span class="online-dot"></span>{onlineUsers} online</span>
      <span class="footer-divider">·</span>
      <span>{formatNumber(totalVisitors)} visitors</span>
      <span class="footer-divider">·</span>
      <a href="/">Home</a>
      <span class="footer-divider">·</span>
      <a href="/boards">Boards</a>
      <span class="footer-divider">·</span>
      <a href="/auth/login">Login</a>
      <span class="footer-divider">·</span>
      <a href="/auth/signup">Sign Up</a>
      <span class="footer-divider">·</span>
      <span>anonymous</span>
      <span class="footer-divider">·</span>
      <span>text-only</span>
      <span class="footer-divider">·</span>
      <span>ephemeral</span>
      <span class="footer-divider">·</span>
      <span>© 2026 AWAKEND</span>
    </div>
  </footer>

</div>

<style>
  /* CSS Variables for theming */
  .app {
    min-height: 100vh;
    display: flex;
    flex-direction: column;
  }

  .app.dark {
    --bg-primary: #000000;
    --bg-secondary: #16181c;
    --bg-hover: #080808;
    --bg-active: #1d1f23;
    --text-primary: #e7e9ea;
    --text-secondary: #71767b;
    --border-color: #2f3336;
    --accent-color: #e7e9ea;
    --btn-bg: #ffffff;
    --btn-text: #000000;
    --header-bg: rgba(0, 0, 0, 0.85);
  }

  .app.light {
    --bg-primary: #ffffff;
    --bg-secondary: #f7f9f9;
    --bg-hover: #f0f2f2;
    --bg-active: #e8eaeb;
    --text-primary: #0f1419;
    --text-secondary: #536471;
    --border-color: #eff3f4;
    --accent-color: #0f1419;
    --btn-bg: #000000;
    --btn-text: #ffffff;
    --header-bg: rgba(255, 255, 255, 0.85);
  }

  .app {
    background: var(--bg-primary);
    color: var(--text-primary);
  }

  /* Header */
  .header {
    position: sticky;
    top: 0;
    background: var(--header-bg);
    backdrop-filter: blur(12px);
    border-bottom: 1px solid var(--border-color);
    z-index: 100;
  }

  .header-content {
    position: relative;
    max-width: 1280px;
    margin: 0 auto;
    padding: 16px 20px;
    display: flex;
    align-items: center;
    justify-content: space-between;
  }

  .logo {
    font-size: 16px;
    font-weight: 700;
    letter-spacing: 2px;
    color: var(--accent-color);
  }

  .nav {
    display: flex;
    align-items: center;
    gap: 24px;
    position: absolute;
    left: 50%;
    transform: translateX(-50%);
  }

  .nav a {
    color: var(--text-secondary);
    font-size: 14px;
    transition: color 0.2s;
  }

  .nav a:hover {
    color: var(--text-primary);
    text-decoration: none;
  }

  .theme-toggle {
    background: none;
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    width: 32px;
    height: 32px;
    border-radius: 50%;
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: background 0.2s, border-color 0.2s;
    padding: 0;
  }

  .theme-toggle svg {
    width: 18px;
    height: 18px;
  }

  .theme-toggle:hover {
    background: var(--bg-hover);
    border-color: var(--accent-color);
  }

  .header-right {
    display: flex;
    align-items: center;
    gap: 16px;
  }

  .nav-link {
    color: var(--text-secondary);
    font-size: 14px;
    font-weight: 500;
    transition: color 0.2s;
  }

  .nav-link:hover {
    color: var(--text-primary);
    text-decoration: none;
  }

  .user-badge {
    color: var(--accent-color);
    font-weight: 600;
    font-size: 14px;
  }

  .logout-btn {
    background: none;
    border: 1px solid var(--border-color);
    color: var(--text-secondary);
    padding: 5px 10px;
    border-radius: 0;
    font-size: 14px;
    cursor: pointer;
    transition: all 0.2s;
  }

  .logout-btn:hover {
    border-color: #ef4444;
    color: #ef4444;
  }

  .auth-link {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 6px 14px;
    border-radius: 0;
    font-size: 14px;
    font-weight: 600;
    transition: opacity 0.2s;
  }

  .auth-link:hover {
    opacity: 0.9;
    text-decoration: none;
  }

  .mod-link {
    color: var(--accent-color) !important;
    font-weight: 600;
  }

  /* Messages Section in Sidebar */
  .messages-section {
    flex: 1;
    display: flex;
    flex-direction: column;
  }

  .messages-section :global(.messages-list-sidebar) {
    flex: 1;
    overflow-y: auto;
  }

  /* Board Section in Sidebar */
  .board-section {
    border-top: 1px solid var(--border-color);
    padding-top: 16px;
  }

  .board-info {
    margin-bottom: 12px;
  }

  .board-link {
    display: flex;
    flex-direction: column;
    gap: 4px;
    text-decoration: none;
    padding: 8px 0;
    transition: opacity 0.2s;
  }

  .board-link:hover {
    opacity: 0.8;
    text-decoration: none;
  }

  .board-name {
    font-weight: 600;
    font-size: 14px;
    color: var(--text-primary);
  }

  .board-meta-text {
    font-size: 12px;
    color: var(--text-secondary);
  }

  .board-updates {
    margin-top: 12px;
  }

  .updates-title {
    font-size: 12px;
    font-weight: 600;
    color: var(--text-secondary);
    text-transform: uppercase;
    letter-spacing: 0.5px;
    margin: 0 0 8px 0;
  }

  .updates-list {
    list-style: none;
    margin: 0;
    padding: 0;
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  .update-item {
    font-size: 12px;
  }

  .update-link {
    display: flex;
    flex-direction: column;
    gap: 2px;
    text-decoration: none;
    padding: 6px 0;
    transition: opacity 0.2s;
  }

  .update-link:hover {
    opacity: 0.8;
    text-decoration: none;
  }

  .update-text {
    color: var(--text-primary);
    font-size: 12px;
    line-height: 1.4;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .update-time {
    color: var(--text-secondary);
    font-size: 11px;
  }

  .no-updates {
    padding: 8px 0;
  }

  .no-updates-text {
    font-size: 12px;
    color: var(--text-secondary);
  }

  /* Layout */
  .layout {
    flex: 1;
    display: flex;
    max-width: 1280px;
    margin: 0 auto;
    width: 100%;
  }

  /* Sidebars */
  .sidebar {
    width: 280px;
    padding: 20px;
    flex-shrink: 0;
    position: sticky;
    top: 0;
    height: 100vh;
    overflow-y: auto;
    overflow-x: hidden;
    align-self: flex-start;
    scrollbar-width: none; /* Firefox */
    -ms-overflow-style: none; /* IE and Edge */
  }

  .sidebar::-webkit-scrollbar {
    display: none; /* Chrome, Safari, Opera */
  }

  .sidebar.left {
    border-right: 1px solid var(--border-color);
  }

  .sidebar.right {
    border-left: 1px solid var(--border-color);
  }

  .sidebar-section {
    margin-bottom: 24px;
  }

  .section-title {
    font-size: 14px;
    font-weight: 700;
    margin-bottom: 14px;
    color: var(--text-primary);
  }

  /* Collapsible Sections */
  .collapsible-section {
    border-bottom: 1px solid var(--border-color);
  }

  .section-header-btn {
    width: 100%;
    display: flex;
    align-items: center;
    justify-content: space-between;
    background: none;
    border: none;
    padding: 0;
    cursor: pointer;
    margin-bottom: 14px;
  }

  .section-header-btn:hover .section-title {
    color: var(--accent-color);
  }

  .section-header-btn .section-title {
    margin-bottom: 0;
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .collapse-icon {
    flex-shrink: 0;
    color: var(--text-secondary);
    transition: transform 0.2s;
  }

  .collapse-icon.expanded {
    transform: rotate(180deg);
  }

  .section-content {
    padding-bottom: 16px;
  }

  .notification-count-badge {
    background: var(--accent-color);
    color: var(--bg-primary);
    font-size: 11px;
    font-weight: 700;
    padding: 2px 6px;
    border-radius: 10px;
    min-width: 18px;
    text-align: center;
  }

  .section-header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    margin-bottom: 14px;
  }

  .section-header .section-title {
    margin-bottom: 0;
  }

  .board-search {
    position: relative;
    flex-shrink: 0;
  }

  .board-search .search-icon {
    position: absolute;
    left: 8px;
    top: 50%;
    transform: translateY(-50%);
    color: var(--text-secondary);
    pointer-events: none;
    z-index: 1;
  }

  .search-input {
    width: 110px;
    padding: 5px 8px 5px 28px;
    font-size: 14px;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    border-radius: 4px;
    outline: none;
    transition: border-color 0.2s, width 0.2s;
  }

  .search-input::placeholder {
    color: var(--text-secondary);
  }

  .search-input:focus {
    border-color: var(--accent-color);
    width: 130px;
  }

  .empty-search {
    color: var(--text-secondary);
    font-size: 14px;
    text-align: center;
    padding: 12px 0;
  }

  .more-btn {
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 6px;
    width: 100%;
    padding: 10px;
    margin-top: 12px;
    font-size: 14px;
    font-weight: 600;
    color: var(--text-secondary);
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 4px;
    cursor: pointer;
    transition: all 0.2s;
  }

  .more-btn:hover {
    color: var(--text-primary);
    border-color: var(--accent-color);
    text-decoration: none;
  }

  .create-board-btn {
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 6px;
    width: 100%;
    padding: 10px;
    margin-top: 12px;
    font-size: 14px;
    font-weight: 600;
    color: var(--accent-color);
    background: transparent;
    border: 1px dashed var(--border-color);
    border-radius: 4px;
    cursor: pointer;
    transition: all 0.2s;
    text-decoration: none;
  }

  .create-board-btn:hover {
    color: var(--text-primary);
    border-color: var(--accent-color);
    background: var(--bg-hover);
    text-decoration: none;
  }

  .create-board-btn svg {
    flex-shrink: 0;
  }

  /* Boards List */
  .list {
    list-style: none;
  }

  .list-item {
    padding: 12px 0;
    border-bottom: 1px solid var(--border-color);
  }

  .list-item:last-child {
    border-bottom: none;
  }

  .board-row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    margin-bottom: 4px;
  }

  .board-link {
    font-weight: 600;
    font-size: 15px;
    color: var(--text-primary);
  }

  .board-link:hover {
    color: var(--accent-color);
    text-decoration: none;
  }

  .join-btn {
    background: transparent;
    border: 1px solid var(--border-color);
    color: var(--text-secondary);
    padding: 3px 10px;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    transition: all 0.2s;
    white-space: nowrap;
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

  .board-meta {
    display: flex;
    flex-direction: column;
    gap: 2px;
  }

  .board-desc {
    font-size: 12px;
    color: var(--text-secondary);
  }

  .member-count {
    font-size: 14px;
    color: var(--accent-color);
    font-weight: 500;
  }

  /* Trending Tags - Black text with translucent colored background */
  .trending-list {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
  }

  .trending-tag {
    background: color-mix(in srgb, var(--tag-bg) 30%, transparent);
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 600;
    padding: 8px 14px;
    cursor: pointer;
    transition: background 0.2s, transform 0.2s;
  }

  .trending-tag:hover {
    background: color-mix(in srgb, var(--tag-bg) 40%, transparent);
    text-decoration: none;
    transform: translateY(-1px);
  }

  /* Dark theme: increase opacity for better visibility */
  .app.dark .trending-tag {
    background: color-mix(in srgb, var(--tag-bg) 35%, transparent);
  }

  .app.dark .trending-tag:hover {
    background: color-mix(in srgb, var(--tag-bg) 55%, transparent);
  }

  /* Profile Card */
  .profile-card-link {
    display: block;
    text-decoration: none;
  }

  .profile-card-link:hover {
    text-decoration: none;
  }

  .profile-card-link:hover .profile-card {
    background: var(--bg-hover);
  }

  .profile-card {
    display: flex;
    align-items: center;
    padding: 12px;
    margin: -12px;
    margin-bottom: 12px;
    border-radius: 8px;
    transition: background 0.2s;
    cursor: pointer;
  }


  .profile-info {
    display: flex;
    flex-direction: column;
    gap: 2px;
  }

  .profile-name {
    font-weight: 600;
    color: var(--text-primary);
    font-size: 14px;
  }

  .mod-tag {
    font-size: 11px;
    color: var(--accent-color);
    font-weight: 500;
  }

  /* Post Limit Display */
  .post-limit-display {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 12px 0;
    border-top: 1px solid var(--border-color);
  }

  .limit-label {
    font-size: 13px;
    color: var(--text-secondary);
  }

  .limit-count {
    font-size: 13px;
    font-weight: 600;
    color: var(--text-primary);
  }

  .auth-prompt {
    text-align: center;
    padding: 16px 0;
  }

  .auth-prompt p {
    color: var(--text-secondary);
    font-size: 11px;
    margin-bottom: 12px;
  }

  .auth-btn {
    display: inline-block;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 8px 16px;
    border-radius: 0;
    font-size: 12px;
    font-weight: 600;
    transition: opacity 0.2s;
  }

  .auth-btn:hover {
    opacity: 0.9;
    text-decoration: none;
  }

  /* Main Content */
  .main {
    flex: 1;
    min-width: 0;
    border-left: 1px solid var(--border-color);
    border-right: 1px solid var(--border-color);
  }

  /* Footer */
  .footer {
    border-top: 1px solid var(--border-color);
    background: var(--bg-primary);
  }

  .footer-inner {
    max-width: 1280px;
    margin: 0 auto;
    padding: 14px 20px;
    display: flex;
    align-items: center;
    justify-content: center;
    flex-wrap: wrap;
    gap: 8px;
    font-size: 12px;
    color: var(--text-secondary);
  }

  .footer-inner a {
    color: var(--text-secondary);
    text-decoration: none;
    transition: color 0.2s;
  }

  .footer-inner a:hover {
    color: var(--text-primary);
  }

  .footer-divider {
    color: var(--border-color);
  }

  .stat-online {
    display: inline-flex;
    align-items: center;
    gap: 5px;
  }

  .online-dot {
    width: 6px;
    height: 6px;
    border-radius: 50%;
    background: #22c55e;
    box-shadow: 0 0 6px rgba(34, 197, 94, 0.6);
    animation: pulse 2s ease-in-out infinite;
  }

  @keyframes pulse {
    0%, 100% {
      opacity: 1;
    }
    50% {
      opacity: 0.6;
    }
  }


  /* Sidebar Header for Mobile */
  .sidebar-header {
    display: none;
    justify-content: space-between;
    align-items: center;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
  }

  .sidebar-header h2 {
    font-size: 14px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0;
  }

  .close-sidebar-btn {
    background: none;
    border: none;
    font-size: 28px;
    color: var(--text-secondary);
    cursor: pointer;
    padding: 0;
    line-height: 1;
  }

  .close-sidebar-btn:hover {
    color: var(--text-primary);
  }

  /* Utility classes */
  .mobile-only {
    display: none;
  }

  .desktop-only {
    display: block;
  }

  /* =====================
     TABLET BREAKPOINT
     ===================== */
  @media (max-width: 1024px) {
    .sidebar.right {
      display: none;
    }

    .sidebar.right.open {
      display: flex;
      flex-direction: column;
      position: fixed;
      top: 0;
      right: 0;
      bottom: 0;
      width: 300px;
      max-width: 85vw;
      z-index: 100;
      background: var(--bg-primary);
      border-left: 1px solid var(--border-color);
      overflow-y: auto;
    }

    .sidebar-header.mobile-only {
      display: flex;
    }

    .desktop-only {
      display: none;
    }

    .layout {
      max-width: 100%;
    }

    .main {
      border-right: none;
    }
  }

  /* =====================
     MOBILE BREAKPOINT
     ===================== */
  @media (max-width: 768px) {
    /* Hide sidebars by default */
    .sidebar {
      display: none;
    }

    /* Show sidebars when open */
    .sidebar.left.open,
    .sidebar.right.open {
      display: flex;
      flex-direction: column;
      position: fixed;
      top: 0;
      bottom: 0;
      width: 300px;
      max-width: 85vw;
      z-index: 100;
      background: var(--bg-primary);
      overflow-y: auto;
    }

    .sidebar.left.open {
      left: 0;
      border-right: 1px solid var(--border-color);
    }

    .sidebar.right.open {
      right: 0;
      border-left: 1px solid var(--border-color);
    }


    .sidebar-header.mobile-only {
      display: flex;
    }

    .mobile-only {
      display: block;
    }

    .desktop-only {
      display: none;
    }

    /* Header adjustments */
    .header-content {
      padding: 12px 16px;
    }

    .logo {
      font-size: 14px;
    }

    .nav {
      display: flex;
      gap: 8px;
    }

    .nav a {
      display: none;
    }


    .header-right {
      gap: 8px;
    }

    .nav-link {
      display: none;
    }

    .user-badge {
      display: none;
    }

    .logout-btn {
      padding: 5px 8px;
      font-size: 10px;
    }

    .auth-link {
      padding: 5px 10px;
      font-size: 11px;
    }

    .theme-toggle {
      width: 28px;
      height: 28px;
    }

    .theme-toggle svg {
      width: 16px;
      height: 16px;
    }

    /* Main content full width */
    .main {
      border-left: none;
      border-right: none;
    }

    /* Footer adjustments */
    .footer-inner {
      padding: 12px 16px;
      font-size: 11px;
      gap: 6px;
    }
  }

  /* =====================
     SMALL MOBILE
     ===================== */
  @media (max-width: 480px) {
    .header-content {
      padding: 10px 12px;
    }

    .logo {
      font-size: 12px;
      letter-spacing: 1px;
    }

    .logout-btn {
      display: none;
    }

    .sidebar.left.open,
    .sidebar.right.open {
      width: 100%;
      max-width: 100%;
    }

    .sidebar {
      padding: 16px;
    }

    .section-title {
      font-size: 12px;
    }

    /* Footer small mobile */
    .footer-inner {
      padding: 10px 12px;
      font-size: 10px;
      gap: 5px;
    }
  }
</style>
