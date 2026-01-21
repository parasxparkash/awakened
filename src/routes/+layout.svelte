<script>
  import { theme, messagesOpen, auth, isAuthenticated, currentUser, remainingPosts, POST_LIMIT, notificationsOpen, unreadCount, notificationStore, activeConversation } from '$lib/stores';
  import { supabase } from '$lib/supabase';
  import { DEFAULT_COMMUNITIES, DEFAULT_TAGS, getTagColor, STORAGE_KEYS, BASE_VISITOR_COUNT } from '$lib/constants';
  import { formatMemberCount } from '$lib/utils';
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

  // User subscriptions
  let userSubscriptions = new Set();
  let loadingSubscription = null; // Track which board is being toggled

  $: communities = data.boards?.length > 0 ? data.boards : DEFAULT_COMMUNITIES;
  $: tags = data.tags?.length > 0 ? data.tags : DEFAULT_TAGS;

  // Community search in sidebar
  let communitySearch = '';
  $: filteredCommunities = communities.filter(b => 
    b.slug.toLowerCase().includes(communitySearch.toLowerCase()) ||
    (b.description && b.description.toLowerCase().includes(communitySearch.toLowerCase()))
  );
  $: displayedCommunities = filteredCommunities.slice(0, 10);
  $: hasMoreCommunities = filteredCommunities.length > 10;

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
      communities = communities;
    } catch (err) {
      console.error('Subscription error:', err);
    }
    
    loadingSubscription = null;
  };

  const handleLogout = async () => {
    await auth.logout();
    userSubscriptions = new Set();
    goto('/');
  };

  const toggleMobileMenu = () => mobileMenuOpen = !mobileMenuOpen;
  const toggleLeftSidebar = () => { leftSidebarOpen = !leftSidebarOpen; rightSidebarOpen = false; };
  const toggleRightSidebar = () => { rightSidebarOpen = !rightSidebarOpen; leftSidebarOpen = false; };
  const closeSidebars = () => { leftSidebarOpen = false; rightSidebarOpen = false; mobileMenuOpen = false; };
  const toggleNotifications = () => notificationsOpen.update(v => !v);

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
        <a href="/boards" class="nav-link">Communities</a>
        {#if $isAuthenticated}
          <span class="user-badge">@{$currentUser?.username}</span>
        {/if}
        <div class="notification-wrapper">
          <button class="notification-btn" on:click={toggleNotifications} title="Notifications">
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9"></path>
              <path d="M13.73 21a2 2 0 0 1-3.46 0"></path>
            </svg>
            {#if $unreadCount > 0}
              <span class="notification-badge">{$unreadCount > 99 ? '99+' : $unreadCount}</span>
            {/if}
          </button>
          <!-- Inline Notification Dropdown -->
          {#if $notificationsOpen}
            <NotificationPanel />
          {/if}
        </div>
        {#if $isAuthenticated}
          <button class="logout-btn" on:click={handleLogout}>Logout</button>
        {:else}
          <a href="/auth/login" class="auth-link">Sign In</a>
        {/if}
        <button class="theme-toggle" on:click={() => theme.toggle()} title="Toggle theme">
          {$theme === 'dark' ? '◐' : '◑'}
        </button>
      </div>
    </div>
  </header>

  <!-- Main Layout -->
  <div class="layout">
    <!-- Left Sidebar: Trending & Communities -->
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
          <h3 class="section-title">Communities</h3>
          <div class="community-search">
            <svg class="search-icon" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <circle cx="11" cy="11" r="8"></circle>
              <path d="m21 21-4.35-4.35"></path>
            </svg>
            <input 
              type="text" 
              placeholder="Search..." 
              bind:value={communitySearch}
              class="search-input"
            />
          </div>
        </div>
        <ul class="list">
          {#each displayedCommunities as b}
            <li class="list-item">
              <div class="community-row">
                <a href={`/b/${b.slug}`} class="community-link" on:click={closeSidebars}>/{b.slug}/</a>
                <button 
                  class="join-btn" 
                  class:joined={isSubscribed(b.id)}
                  class:loading={loadingSubscription === b.id}
                  on:click={(e) => toggleSubscription(b, e)}
                  disabled={loadingSubscription === b.id}
                  title={isSubscribed(b.id) ? 'Leave community' : 'Join community'}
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
              <div class="community-meta">
                <span class="community-desc">{b.description}</span>
                <span class="member-count">{formatMemberCount(b.member_count)} members</span>
              </div>
            </li>
          {:else}
            <li class="list-item empty-search">
              <span>No communities found</span>
            </li>
          {/each}
        </ul>
        {#if hasMoreCommunities || communities.length > 10}
          <a href="/boards" class="more-btn" on:click={closeSidebars}>
            <span>View All Communities</span>
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <path d="m9 18 6-6-6-6"></path>
            </svg>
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

    <!-- Right Sidebar: Profile & Messages -->
    <aside class="sidebar right" class:open={rightSidebarOpen}>
      <div class="sidebar-header mobile-only">
        <h2>Profile</h2>
        <button class="close-sidebar-btn" on:click={closeSidebars} aria-label="Close menu">×</button>
      </div>
      <div class="sidebar-section">
        <h3 class="section-title desktop-only">Profile</h3>
        {#if $isAuthenticated && $currentUser}
          <a href="/profile" class="profile-card-link" on:click={closeSidebars}>
            <div class="profile-card">
              <div class="avatar">{$currentUser.username.charAt(0).toUpperCase()}</div>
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
            <p>Sign in to post and participate in the community</p>
            <a href="/auth/login" class="auth-btn" on:click={closeSidebars}>Sign In / Sign Up</a>
          </div>
        {/if}
      </div>
      
      <div class="sidebar-section messages-section">
        <h3 class="section-title">Messages</h3>
        <MessagesModal inline={true} />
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
      <a href="/boards">Communities</a>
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
    font-size: 14px;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: background 0.2s, border-color 0.2s;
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

  /* Notification Wrapper & Button */
  .notification-wrapper {
    position: relative;
  }

  .notification-btn {
    position: relative;
    background: none;
    border: none;
    padding: 6px;
    cursor: pointer;
    color: var(--text-secondary);
    display: flex;
    align-items: center;
    justify-content: center;
    transition: color 0.2s;
    border-radius: 50%;
  }

  .notification-btn:hover {
    color: var(--text-primary);
    background: var(--bg-hover);
  }

  .notification-badge {
    position: absolute;
    top: 0;
    right: 0;
    min-width: 16px;
    height: 16px;
    padding: 0 4px;
    background: #ef4444;
    color: #fff;
    font-size: 10px;
    font-weight: 700;
    border-radius: 8px;
    display: flex;
    align-items: center;
    justify-content: center;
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

  .community-search {
    position: relative;
    display: flex;
    align-items: center;
  }

  .search-icon {
    position: absolute;
    left: 8px;
    color: var(--text-secondary);
    pointer-events: none;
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

  /* Communities List */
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

  .community-row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    margin-bottom: 4px;
  }

  .community-link {
    font-weight: 600;
    font-size: 15px;
    color: var(--text-primary);
  }

  .community-link:hover {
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

  .community-meta {
    display: flex;
    flex-direction: column;
    gap: 2px;
  }

  .community-desc {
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
    background: color-mix(in srgb, var(--tag-bg) 12%, transparent);
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 600;
    padding: 8px 14px;
    cursor: pointer;
    transition: background 0.2s, transform 0.2s;
  }

  .trending-tag:hover {
    background: color-mix(in srgb, var(--tag-bg) 20%, transparent);
    text-decoration: none;
    transform: translateY(-1px);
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
    gap: 12px;
    padding: 12px;
    margin: -12px;
    margin-bottom: 12px;
    border-radius: 8px;
    transition: background 0.2s;
    cursor: pointer;
  }

  .avatar {
    width: 44px;
    height: 44px;
    background: var(--btn-bg, #fff);
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 600;
    font-size: 16px;
    color: var(--btn-text, #000);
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

  /* Mobile Menu Button */
  .mobile-menu-btn {
    display: none;
    flex-direction: column;
    justify-content: center;
    gap: 4px;
    background: none;
    border: none;
    padding: 8px;
    cursor: pointer;
  }

  .hamburger-line {
    width: 20px;
    height: 2px;
    background: var(--text-primary);
    border-radius: 1px;
    transition: transform 0.2s, opacity 0.2s;
  }

  /* Mobile Profile Button */
  .mobile-profile-btn {
    display: none;
    background: var(--accent-color);
    border: none;
    width: 32px;
    height: 32px;
    border-radius: 50%;
    cursor: pointer;
    align-items: center;
    justify-content: center;
  }

  .profile-icon {
    font-weight: 600;
    font-size: 14px;
    color: #fff;
  }

  /* Mobile Overlay */
  .mobile-overlay {
    display: none;
    position: fixed;
    inset: 0;
    background: rgba(0, 0, 0, 0.6);
    z-index: 90;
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

    .mobile-profile-btn {
      display: flex;
    }

    .mobile-overlay {
      display: block;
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

    /* Show mobile menu button */
    .mobile-menu-btn {
      display: flex;
    }

    .mobile-profile-btn {
      display: flex;
    }

    .mobile-overlay {
      display: block;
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

    .nav .notification-btn {
      display: flex;
    }

    .nav.open {
      display: flex;
      flex-direction: column;
      position: absolute;
      top: 100%;
      left: 0;
      right: 0;
      background: var(--bg-primary);
      border-bottom: 1px solid var(--border-color);
      padding: 16px;
      gap: 16px;
    }

    .nav.open a {
      display: block;
    }

    .header-actions {
      gap: 12px;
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
      font-size: 12px;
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
