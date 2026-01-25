<script>
  import { notificationsOpen, notificationStore, unreadCount, currentUser, isAuthenticated } from '$lib/stores';
  import { goto } from '$app/navigation';
  import { onDestroy } from 'svelte';
  import { supabase } from '$lib/supabase';
  import { formatTimeAgo } from '$lib/utils';

  export let inline = false;

  // Get icon for notification type
  const getIcon = (type) => {
    switch (type) {
      case 'message': return '✉';
      case 'reply': return '↩';
      case 'mention': return '@';
      case 'community_post': return '📢';
      default: return '🔔';
    }
  };

  // Handle notification click
  const handleClick = async (notification) => {
    // Mark as read
    if (!notification.is_read) {
      await notificationStore.markRead(notification.id);
    }

    // Navigate based on type
    if (notification.reference_type === 'thread' && notification.reference_id) {
      goto(`/t/${notification.reference_id}`);
    } else if (notification.reference_type === 'conversation' && notification.reference_id) {
      // Open messages modal with this conversation
      goto('/');
    } else if (notification.board_slug) {
      goto(`/b/${notification.board_slug}`);
    }

    if (!inline) {
      notificationsOpen.set(false);
    }
  };

  // Mark all as read
  const markAllRead = async () => {
    if ($currentUser?.id) {
      await notificationStore.markAllRead($currentUser.id);
    }
  };

  // Close panel
  const closePanel = () => {
    notificationsOpen.set(false);
  };

  // Subscribe to realtime notifications
  const subscribeToNotifications = (userId) => {
    if (channel) channel.unsubscribe();
    
    channel = supabase
      .channel(`notifications:${userId}`)
      .on('postgres_changes', {
        event: 'INSERT',
        schema: 'public',
        table: 'notifications',
        filter: `user_id=eq.${userId}`
      }, (payload) => {
        notificationStore.add(payload.new);
      })
      .subscribe();
  };

  // Load notifications when user is authenticated
  $: if ($isAuthenticated && $currentUser?.id) {
    notificationStore.load($currentUser.id);
    subscribeToNotifications($currentUser.id);
  }

  onDestroy(() => {
    if (channel) channel.unsubscribe();
  });

  // Get notifications from store
  let notifications = [];
  notificationStore.subscribe(value => {
    notifications = value;
  });
</script>

<div class="notification-panel" class:inline={inline} on:click|stopPropagation role="dialog" aria-label="Notifications panel">
  {#if !inline}
    <div class="panel-header">
      <h3>Notifications</h3>
      <div class="header-actions">
        {#if $unreadCount > 0}
          <button class="mark-read-btn" on:click={markAllRead}>Mark all read</button>
        {/if}
        <button class="close-btn" on:click={closePanel}>×</button>
      </div>
    </div>
  {:else}
    <div class="panel-header-inline">
      {#if $unreadCount > 0}
        <button class="mark-read-btn-inline" on:click={markAllRead}>Mark all read</button>
      {/if}
    </div>
  {/if}

  <div class="notification-list" class:inline-list={inline}>
    {#if !$isAuthenticated}
      <div class="empty-state">
        <p>Sign in to receive notifications</p>
      </div>
    {:else if notifications.length === 0}
      <div class="empty-state">
        <p>No notifications yet</p>
        <span class="empty-hint">You'll be notified about messages and community activity</span>
      </div>
    {:else}
      {#each notifications as notification}
        <button 
          class="notification-item" 
          class:unread={!notification.is_read}
          on:click={() => handleClick(notification)}
        >
          <div class="notification-icon">{getIcon(notification.type)}</div>
          <div class="notification-content">
            <span class="notification-title">{notification.title}</span>
            {#if notification.content}
              <span class="notification-preview">{notification.content}</span>
            {/if}
            <span class="notification-time">{formatTimeAgo(notification.created_at)}</span>
          </div>
          {#if !notification.is_read}
            <div class="unread-dot"></div>
          {/if}
        </button>
      {/each}
    {/if}
  </div>
</div>

{#if !inline}
  <!-- Click outside to close -->
  <div class="dropdown-backdrop" role="button" tabindex="0" on:click={closePanel} on:keydown={(e) => (e.key === 'Escape' || e.key === 'Enter') && closePanel()} aria-label="Close notifications"></div>
{/if}

<style>
  .dropdown-backdrop {
    position: fixed;
    inset: 0;
    z-index: 99;
    cursor: pointer;
  }

  .dropdown-backdrop:focus {
    outline: none;
  }

  .notification-panel {
    position: absolute;
    top: 100%;
    right: 0;
    margin-top: 8px;
    width: 360px;
    max-width: calc(100vw - 40px);
    max-height: calc(100vh - 100px);
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 12px;
    display: flex;
    flex-direction: column;
    overflow: hidden;
    box-shadow: 0 4px 20px rgba(0, 0, 0, 0.3);
    z-index: 100;
  }

  .notification-panel.inline {
    position: static;
    width: 100%;
    background: transparent;
    border: none;
    border-radius: 0;
    box-shadow: none;
    margin-top: 0;
    max-height: none;
  }

  .panel-header-inline {
    display: flex;
    justify-content: flex-end;
    padding: 8px 0;
    margin-bottom: 8px;
  }

  .mark-read-btn-inline {
    background: none;
    border: none;
    color: var(--accent-color);
    font-size: 12px;
    cursor: pointer;
    padding: 0;
  }

  .mark-read-btn-inline:hover {
    text-decoration: underline;
  }

  .notification-list.inline-list {
    max-height: 400px;
  }

  .panel-header {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 16px;
    border-bottom: 1px solid var(--border-color);
  }

  .panel-header h3 {
    font-size: 16px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0;
  }

  .header-actions {
    display: flex;
    align-items: center;
    gap: 12px;
  }

  .mark-read-btn {
    background: none;
    border: none;
    color: var(--accent-color);
    font-size: 12px;
    cursor: pointer;
    padding: 0;
  }

  .mark-read-btn:hover {
    text-decoration: underline;
  }

  .close-btn {
    background: none;
    border: none;
    font-size: 20px;
    color: var(--text-secondary);
    cursor: pointer;
    padding: 0;
    line-height: 1;
  }

  .close-btn:hover {
    color: var(--text-primary);
  }

  .notification-list {
    flex: 1;
    overflow-y: auto;
    max-height: 400px;
  }

  .notification-item {
    width: 100%;
    display: flex;
    align-items: flex-start;
    gap: 12px;
    padding: 14px 16px;
    border: none;
    background: none;
    cursor: pointer;
    text-align: left;
    transition: background 0.2s;
    border-bottom: 1px solid var(--border-color);
  }

  .notification-item:last-child {
    border-bottom: none;
  }

  .notification-item:hover {
    background: var(--bg-hover);
  }

  .notification-item.unread {
    background: var(--bg-secondary);
  }

  .notification-item.unread:hover {
    background: var(--bg-hover);
  }

  .notification-icon {
    width: 36px;
    height: 36px;
    background: var(--bg-secondary);
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 16px;
    flex-shrink: 0;
  }

  .notification-content {
    flex: 1;
    min-width: 0;
    display: flex;
    flex-direction: column;
    gap: 2px;
  }

  .notification-title {
    font-weight: 600;
    color: var(--text-primary);
    font-size: 13px;
    line-height: 1.3;
  }

  .notification-preview {
    font-size: 12px;
    color: var(--text-secondary);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .notification-time {
    font-size: 11px;
    color: var(--text-secondary);
    margin-top: 2px;
  }

  .unread-dot {
    width: 8px;
    height: 8px;
    background: var(--accent-color);
    border-radius: 50%;
    flex-shrink: 0;
    margin-top: 4px;
  }

  .empty-state {
    padding: 40px 20px;
    text-align: center;
    color: var(--text-secondary);
  }


  .empty-state p {
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .empty-hint {
    font-size: 12px;
    display: block;
  }

  /* =====================
     RESPONSIVE STYLES
     ===================== */
  @media (max-width: 768px) {
    .notification-panel:not(.inline) {
      right: -10px;
      width: calc(100vw - 20px);
      max-width: 100%;
    }

    .panel-header {
      padding: 12px 14px;
    }

    .panel-header h3 {
      font-size: 15px;
    }

    .notification-item {
      padding: 12px 14px;
      gap: 10px;
    }

    .notification-icon {
      width: 32px;
      height: 32px;
      font-size: 14px;
    }

    .notification-title {
      font-size: 13px;
    }

    .notification-preview {
      font-size: 12px;
    }

    .notification-time {
      font-size: 10px;
    }
  }

  @media (max-width: 480px) {
    .notification-panel:not(.inline) {
      position: fixed;
      top: 55px;
      right: 0;
      left: 0;
      width: 100%;
      border-radius: 0;
      border-left: none;
      border-right: none;
      max-height: calc(100vh - 55px);
      margin-top: 0;
    }

    .notification-list {
      max-height: none;
    }

    .empty-state {
      padding: 32px 16px;
    }
  }
</style>
