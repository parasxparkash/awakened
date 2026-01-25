<script>
  import { supabase } from '$lib/supabase';
  import { isAuthenticated, currentUser, isModerator } from '$lib/stores';
  import { goto } from '$app/navigation';
  import { onMount } from 'svelte';
  import { sanitizeText } from '$lib/sanitize';

  let threads = [];
  let pending = [];
  let reports = [];
  let bannedUsers = [];
  let activeTab = 'reports';
  let loading = true;

  // Ban modal state
  let showBanModal = false;
  let banTarget = null;
  let banReason = '';
  let banPermanent = false;
  let banning = false;

  onMount(async () => {
    // Check if user is authenticated and is moderator
    if (!$isAuthenticated) {
      goto('/auth');
      return;
    }
    
    // Wait a bit for auth to fully load
    await new Promise(r => setTimeout(r, 500));
    
    if (!$currentUser?.is_moderator) {
      goto('/');
      return;
    }

    await loadData();
  });

  async function loadData() {
    loading = true;
    
    // Load threads
    const { data: threadsData } = await supabase
      .from('threads')
      .select('*, boards(slug)')
      .order('created_at', { ascending: false })
      .limit(50);
    threads = threadsData || [];

    // Load pending posts
    const { data: pendingData } = await supabase
      .from('pending_posts')
      .select('*')
      .order('created_at', { ascending: false });
    pending = pendingData || [];

    // Load reports
    const { data: reportsData } = await supabase
      .from('reports')
      .select('*, posts(content, anon_hash, user_id)')
      .eq('status', 'pending')
      .order('created_at', { ascending: false });
    reports = reportsData || [];

    // Load banned users
    const { data: bannedData } = await supabase
      .from('users')
      .select('*')
      .eq('is_banned', true)
      .order('banned_at', { ascending: false });
    bannedUsers = bannedData || [];

    loading = false;
  }

  async function pinThread(id, pinned) {
    await supabase
      .from('threads')
      .update({ pinned: !pinned })
      .eq('id', id);
    
    const idx = threads.findIndex(t => t.id === id);
    if (idx !== -1) {
      threads[idx].pinned = !pinned;
      threads = threads;
    }
  }

  async function approvePost(p) {
    // Move from pending to posts
    const { error } = await supabase.from('posts').insert({
      thread_id: p.thread_id,
      content: p.content,
      anon_hash: p.anon_hash,
      tripcode: p.tripcode,
      user_id: p.user_id
    });
    
    if (!error) {
      await supabase.from('pending_posts').delete().eq('id', p.id);
      pending = pending.filter(pp => pp.id !== p.id);
    }
  }

  async function rejectPost(p) {
    await supabase.from('pending_posts').delete().eq('id', p.id);
    pending = pending.filter(pp => pp.id !== p.id);
  }

  async function reviewReport(report, action) {
    const { error } = await supabase
      .from('reports')
      .update({
        status: action === 'dismiss' ? 'dismissed' : 'action_taken',
        reviewed_by: $currentUser.id,
        reviewed_at: new Date().toISOString(),
        action_taken: action
      })
      .eq('id', report.id);

    if (!error) {
      if (action === 'hide') {
        // Hide the post
        await supabase
          .from('posts')
          .update({ is_hidden: true })
          .eq('id', report.post_id);
      }
      
      reports = reports.filter(r => r.id !== report.id);
    }
  }

  function openBanModal(userId, anonHash) {
    banTarget = { userId, anonHash };
    banReason = '';
    banPermanent = false;
    showBanModal = true;
  }

  function closeBanModal() {
    showBanModal = false;
    banTarget = null;
    banReason = '';
  }

  async function banUser() {
    if (!banTarget || !banReason.trim()) return;
    
    banning = true;

    try {
      // Update user as banned
      await supabase
        .from('users')
        .update({
          is_banned: true,
          ban_reason: banReason,
          banned_at: new Date().toISOString(),
          banned_by: $currentUser.id
        })
        .eq('id', banTarget.userId);

      // Create ban record
      await supabase
        .from('bans')
        .insert({
          user_id: banTarget.userId,
          banned_by: $currentUser.id,
          reason: banReason,
          is_permanent: banPermanent
        });

      closeBanModal();
      await loadData();
    } catch (err) {
      console.error('Ban error:', err);
    } finally {
      banning = false;
    }
  }

  async function unbanUser(userId) {
    await supabase
      .from('users')
      .update({
        is_banned: false,
        ban_reason: null,
        banned_at: null,
        banned_by: null
      })
      .eq('id', userId);

    // Update ban record
    await supabase
      .from('bans')
      .update({
        lifted_at: new Date().toISOString(),
        lifted_by: $currentUser.id
      })
      .eq('user_id', userId)
      .is('lifted_at', null);

    bannedUsers = bannedUsers.filter(u => u.id !== userId);
  }

  function formatTime(timestamp) {
    if (!timestamp) return 'N/A';
    return new Date(timestamp).toLocaleString();
  }
</script>

{#if !$isModerator}
  <div class="access-denied">
    <h1>Access Denied</h1>
    <p>You must be a moderator to view this page.</p>
    <a href="/" class="back-link">Go Home</a>
  </div>
{:else}
  <div class="mod-page">
    <div class="mod-header">
      <h1>Moderator Panel</h1>
      <p class="mod-subtitle">Manage reports, posts, and users</p>
    </div>

    <div class="tabs">
      <button 
        class="tab" 
        class:active={activeTab === 'reports'}
        on:click={() => activeTab = 'reports'}
      >
        Reports
        {#if reports.length > 0}
          <span class="badge">{reports.length}</span>
        {/if}
      </button>
      <button 
        class="tab" 
        class:active={activeTab === 'pending'}
        on:click={() => activeTab = 'pending'}
      >
        Pending Posts
        {#if pending.length > 0}
          <span class="badge">{pending.length}</span>
        {/if}
      </button>
      <button 
        class="tab" 
        class:active={activeTab === 'threads'}
        on:click={() => activeTab = 'threads'}
      >
        Threads
      </button>
      <button 
        class="tab" 
        class:active={activeTab === 'bans'}
        on:click={() => activeTab = 'bans'}
      >
        Banned Users
        {#if bannedUsers.length > 0}
          <span class="badge danger">{bannedUsers.length}</span>
        {/if}
      </button>
    </div>

    {#if loading}
      <div class="loading">Loading...</div>
    {:else}
      <div class="tab-content">
        <!-- Reports Tab -->
        {#if activeTab === 'reports'}
          <div class="section">
            <h2>Pending Reports</h2>
            {#if reports.length === 0}
              <div class="empty-state">No pending reports</div>
            {:else}
              {#each reports as report}
                <div class="card report-card">
                  <div class="card-header">
                    <span class="report-reason">{sanitizeText(report.reason)}</span>
                    <span class="report-time">{formatTime(report.created_at)}</span>
                  </div>
                  
                  <div class="reported-content">
                    <span class="content-label">Reported post by Anon-{report.posts?.anon_hash || '???'}:</span>
                    <p>{sanitizeText(report.posts?.content || 'Post not found')}</p>
                  </div>
                  
                  <div class="card-actions">
                    <button class="action-btn danger" on:click={() => reviewReport(report, 'hide')}>
                      Hide Post
                    </button>
                    {#if report.posts?.user_id}
                      <button class="action-btn warning" on:click={() => openBanModal(report.posts.user_id, report.posts.anon_hash)}>
                        Ban User
                      </button>
                    {/if}
                    <button class="action-btn secondary" on:click={() => reviewReport(report, 'dismiss')}>
                      Dismiss
                    </button>
                  </div>
                </div>
              {/each}
            {/if}
          </div>
        {/if}

        <!-- Pending Posts Tab -->
        {#if activeTab === 'pending'}
          <div class="section">
            <h2>Pending Posts (Sensitive Boards)</h2>
            {#if pending.length === 0}
              <div class="empty-state">No pending posts</div>
            {:else}
              {#each pending as p}
                <div class="card">
                  <div class="card-header">
                    <span class="post-author">Anon-{p.anon_hash}</span>
                    <span class="post-time">{formatTime(p.created_at)}</span>
                  </div>
                  <p class="post-content">{p.content}</p>
                  <div class="card-actions">
                    <button class="action-btn primary" on:click={() => approvePost(p)}>
                      Approve
                    </button>
                    <button class="action-btn danger" on:click={() => rejectPost(p)}>
                      Reject
                    </button>
                  </div>
                </div>
              {/each}
            {/if}
          </div>
        {/if}

        <!-- Threads Tab -->
        {#if activeTab === 'threads'}
          <div class="section">
            <h2>Manage Threads</h2>
            {#if threads.length === 0}
              <div class="empty-state">No threads</div>
            {:else}
              {#each threads as t}
                <div class="card thread-card">
                  <div class="card-header">
                    <span class="thread-title">{t.title}</span>
                    <span class="thread-board">/{t.boards?.slug}/</span>
                  </div>
                  {#if t.pinned}
                    <span class="pin-badge">Pinned</span>
                  {/if}
                  <div class="card-actions">
                    <button 
                      class="action-btn" 
                      class:primary={!t.pinned}
                      class:secondary={t.pinned}
                      on:click={() => pinThread(t.id, t.pinned)}
                    >
                      {t.pinned ? 'Unpin' : 'Pin'}
                    </button>
                  </div>
                </div>
              {/each}
            {/if}
          </div>
        {/if}

        <!-- Banned Users Tab -->
        {#if activeTab === 'bans'}
          <div class="section">
            <h2>Banned Users</h2>
            {#if bannedUsers.length === 0}
              <div class="empty-state">No banned users</div>
            {:else}
              {#each bannedUsers as user}
                <div class="card ban-card">
                  <div class="card-header">
                    <span class="user-name">@{user.username}</span>
                    <span class="user-hash">Anon-{user.anon_hash}</span>
                  </div>
                  <div class="ban-info">
                    <span class="ban-label">Reason:</span>
                    <p>{sanitizeText(user.ban_reason)}</p>
                    <span class="ban-date">Banned: {formatTime(user.banned_at)}</span>
                  </div>
                  <div class="card-actions">
                    <button class="action-btn primary" on:click={() => unbanUser(user.id)}>
                      Unban
                    </button>
                  </div>
                </div>
              {/each}
            {/if}
          </div>
        {/if}
      </div>
    {/if}
  </div>
{/if}

<!-- Ban Modal -->
{#if showBanModal}
  <div class="modal-backdrop" on:click={closeBanModal}>
    <div class="modal" on:click|stopPropagation>
      <div class="modal-header">
        <h2>Ban User</h2>
        <button class="close-btn" on:click={closeBanModal}>×</button>
      </div>
      <div class="modal-content">
        <p class="ban-target">Banning: <strong>Anon-{banTarget?.anonHash}</strong></p>
        
        <div class="form-group">
          <label>Reason for ban:</label>
          <textarea 
            bind:value={banReason}
            placeholder="Enter reason for ban..."
            rows="3"
            disabled={banning}
          ></textarea>
        </div>

        <label class="checkbox-label">
          <input type="checkbox" bind:checked={banPermanent} disabled={banning} />
          <span>Permanent ban</span>
        </label>
      </div>
      <div class="modal-footer">
        <button class="action-btn secondary" on:click={closeBanModal} disabled={banning}>
          Cancel
        </button>
        <button 
          class="action-btn danger" 
          on:click={banUser}
          disabled={banning || !banReason.trim()}
        >
          {banning ? 'Banning...' : 'Ban User'}
        </button>
      </div>
    </div>
  </div>
{/if}

<style>
  .mod-page {
    padding: 20px;
    max-width: 900px;
    margin: 0 auto;
  }

  .mod-header {
    margin-bottom: 24px;
  }

  .mod-header h1 {
    font-size: 28px;
    font-weight: 700;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .mod-subtitle {
    color: var(--text-secondary);
    font-size: 14px;
  }

  .access-denied {
    padding: 48px 20px;
    text-align: center;
  }

  .access-denied h1 {
    color: #ef4444;
    margin-bottom: 8px;
  }

  .access-denied p {
    color: var(--text-secondary);
    margin-bottom: 16px;
  }

  .back-link {
    color: var(--text-primary);
  }

  .tabs {
    display: flex;
    gap: 4px;
    border-bottom: 1px solid var(--border-color);
    margin-bottom: 24px;
  }

  .tab {
    background: none;
    border: none;
    color: var(--text-secondary);
    padding: 12px 16px;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    border-bottom: 2px solid transparent;
    transition: all 0.2s;
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .tab:hover {
    color: var(--text-primary);
  }

  .tab.active {
    color: var(--text-primary);
    border-bottom-color: var(--text-primary);
  }

  .badge {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 2px 8px;
    border-radius: 0;
    font-size: 12px;
  }

  .badge.danger {
    background: #ef4444;
  }

  .loading {
    text-align: center;
    padding: 48px;
    color: var(--text-secondary);
  }

  .section h2 {
    font-size: 18px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 16px;
  }

  .empty-state {
    text-align: center;
    padding: 32px;
    color: var(--text-secondary);
    background: var(--bg-secondary);
    border-radius: 12px;
  }

  .card {
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 12px;
    padding: 16px;
    margin-bottom: 12px;
  }

  .card-header {
    display: flex;
    justify-content: space-between;
    align-items: center;
    margin-bottom: 12px;
  }

  .report-reason {
    font-weight: 600;
    color: #ef4444;
  }

  .report-time, .post-time {
    color: var(--text-secondary);
    font-size: 13px;
  }

  .reported-content {
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    padding: 12px;
    margin-bottom: 12px;
  }

  .content-label {
    display: block;
    font-size: 12px;
    color: var(--text-secondary);
    margin-bottom: 4px;
  }

  .reported-content p, .post-content {
    color: var(--text-primary);
    font-size: 14px;
    margin: 0;
    line-height: 1.5;
  }

  .post-author, .user-name {
    font-weight: 600;
    color: var(--text-primary);
  }

  .user-hash {
    color: var(--text-secondary);
    font-size: 13px;
  }

  .thread-title {
    font-weight: 600;
    color: var(--text-primary);
  }

  .thread-board {
    color: var(--text-secondary);
    font-size: 13px;
  }

  .pin-badge {
    display: inline-block;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 2px 8px;
    border-radius: 4px;
    font-size: 11px;
    font-weight: 600;
    margin-bottom: 12px;
  }

  .ban-info {
    margin-bottom: 12px;
  }

  .ban-label {
    font-size: 12px;
    color: var(--text-secondary);
  }

  .ban-info p {
    color: var(--text-primary);
    margin: 4px 0;
  }

  .ban-date {
    font-size: 12px;
    color: var(--text-secondary);
  }

  .card-actions {
    display: flex;
    gap: 8px;
    flex-wrap: wrap;
  }

  .action-btn {
    padding: 8px 16px;
    border: none;
    border-radius: 0;
    font-size: 13px;
    font-weight: 600;
    cursor: pointer;
    transition: opacity 0.2s;
  }

  .action-btn:hover:not(:disabled) {
    opacity: 0.9;
  }

  .action-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .action-btn.primary {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
  }

  .action-btn.secondary {
    background: var(--bg-primary);
    color: var(--text-primary);
    border: 1px solid var(--border-color);
  }

  .action-btn.danger {
    background: #ef4444;
    color: #fff;
  }

  .action-btn.warning {
    background: #f59e0b;
    color: #fff;
  }

  /* Modal Styles */
  .modal-backdrop {
    position: fixed;
    top: 0;
    left: 0;
    right: 0;
    bottom: 0;
    background: rgba(0, 0, 0, 0.7);
    display: flex;
    align-items: center;
    justify-content: center;
    z-index: 1000;
    padding: 20px;
  }

  .modal {
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 16px;
    width: 100%;
    max-width: 440px;
  }

  .modal-header {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
  }

  .modal-header h2 {
    font-size: 18px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0;
  }

  .close-btn {
    background: none;
    border: none;
    color: var(--text-secondary);
    font-size: 24px;
    cursor: pointer;
    padding: 0;
    width: 32px;
    height: 32px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 50%;
  }

  .close-btn:hover {
    background: var(--bg-hover);
  }

  .modal-content {
    padding: 20px;
  }

  .ban-target {
    color: var(--text-secondary);
    margin-bottom: 16px;
  }

  .ban-target strong {
    color: var(--text-primary);
  }

  .form-group {
    margin-bottom: 16px;
  }

  .form-group label {
    display: block;
    font-size: 14px;
    font-weight: 500;
    color: var(--text-primary);
    margin-bottom: 8px;
  }

  .form-group textarea {
    width: 100%;
    padding: 12px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    color: var(--text-primary);
    font-size: 14px;
    resize: vertical;
  }

  .form-group textarea:focus {
    outline: none;
    border-color: var(--text-primary);
  }

  .checkbox-label {
    display: flex;
    align-items: center;
    gap: 8px;
    color: var(--text-primary);
    font-size: 14px;
    cursor: pointer;
  }

  .checkbox-label input {
    accent-color: var(--text-primary);
  }

  .modal-footer {
    display: flex;
    justify-content: flex-end;
    gap: 12px;
    padding: 16px 20px;
    border-top: 1px solid var(--border-color);
  }

  /* Responsive */
  @media (max-width: 768px) {
    .mod-page {
      padding: 16px;
    }

    .mod-header h1 {
      font-size: 22px;
    }

    .mod-subtitle {
      font-size: 13px;
    }

    .tabs {
      overflow-x: auto;
      -webkit-overflow-scrolling: touch;
      gap: 0;
    }

    .tab {
      padding: 10px 12px;
      font-size: 13px;
      white-space: nowrap;
      flex-shrink: 0;
    }

    .badge {
      font-size: 11px;
      padding: 1px 6px;
    }

    .section h2 {
      font-size: 16px;
    }

    .card {
      padding: 14px;
      border-radius: 10px;
    }

    .card-header {
      flex-direction: column;
      align-items: flex-start;
      gap: 4px;
    }

    .report-reason, .thread-title, .post-author {
      font-size: 14px;
    }

    .reported-content {
      padding: 10px;
    }

    .reported-content p, .post-content {
      font-size: 13px;
    }

    .card-actions {
      flex-direction: column;
    }

    .action-btn {
      width: 100%;
      padding: 10px 16px;
      text-align: center;
    }

    .empty-state {
      padding: 24px;
    }

    /* Modal */
    .modal-backdrop {
      padding: 16px;
    }

    .modal {
      border-radius: 12px;
    }

    .modal-header {
      padding: 14px 16px;
    }

    .modal-header h2 {
      font-size: 16px;
    }

    .modal-content {
      padding: 16px;
    }

    .form-group textarea {
      font-size: 16px; /* Prevents iOS zoom */
    }

    .modal-footer {
      flex-direction: column;
      gap: 10px;
      padding: 14px 16px;
    }

    .modal-footer .action-btn {
      width: 100%;
    }
  }

  @media (max-width: 480px) {
    .mod-page {
      padding: 12px;
    }

    .mod-header h1 {
      font-size: 20px;
    }

    .tab {
      padding: 8px 10px;
      font-size: 12px;
    }

    .card {
      padding: 12px;
    }

    .access-denied {
      padding: 32px 16px;
    }

    .access-denied h1 {
      font-size: 20px;
    }
  }
</style>
