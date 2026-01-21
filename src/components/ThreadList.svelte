<script>
  export let threads = [];
  export let showStats = false;

  const formatTime = (timestamp) => {
    if (!timestamp) return '';
    const date = new Date(timestamp);
    const now = new Date();
    const diff = Math.floor((now - date) / 1000);
    
    // Less than 60 seconds - show seconds
    if (diff < 60) return `${diff}s ago`;
    
    // Less than 60 minutes - show minutes and seconds
    if (diff < 3600) {
      const mins = Math.floor(diff / 60);
      const secs = diff % 60;
      return secs > 0 ? `${mins}m ${secs}s ago` : `${mins}m ago`;
    }
    
    // Less than 24 hours - show hours and minutes
    if (diff < 86400) {
      const hrs = Math.floor(diff / 3600);
      const mins = Math.floor((diff % 3600) / 60);
      return mins > 0 ? `${hrs}h ${mins}m ago` : `${hrs}h ago`;
    }
    
    // Days
    const days = Math.floor(diff / 86400);
    const hrs = Math.floor((diff % 86400) / 3600);
    return hrs > 0 ? `${days}d ${hrs}h ago` : `${days}d ago`;
  };

  const formatUpvotes = (count) => {
    if (!count || count === 0) return '0';
    if (count >= 1000) return `${(count / 1000).toFixed(1)}k`;
    return count.toString();
  };
</script>

<div class="thread-list">
  {#each threads as t}
    <a href={`/t/${t.id}`} class="thread-item">
      {#if showStats && t.totalUpvotes !== undefined}
        <div class="upvote-badge" class:has-votes={t.totalUpvotes > 0}>
          <span>{formatUpvotes(t.totalUpvotes)}</span>
        </div>
      {/if}
      {#if t.pinned}
        <span class="pin-badge">Pinned</span>
      {/if}
      <span class="thread-title">{t.title}</span>
      <span class="thread-time">{formatTime(t.created_at)}</span>
    </a>
  {:else}
    <div class="empty">
      <p>No threads yet</p>
      <span>Start a discussion</span>
    </div>
  {/each}
</div>

<style>
  .thread-list {
    display: flex;
    flex-direction: column;
  }

  .thread-item {
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
    transition: background 0.2s;
  }

  .thread-item:hover {
    background: var(--bg-hover);
    text-decoration: none;
  }

  .pin-badge {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 2px 8px;
    border-radius: 4px;
    font-size: 14px;
    font-weight: 600;
    text-transform: uppercase;
  }

  .upvote-badge {
    display: flex;
    align-items: center;
    justify-content: center;
    min-width: 40px;
    padding: 6px 12px;
    background: var(--bg-secondary, #f3f4f6);
    border: 1px solid var(--border-color);
    border-radius: 6px;
    color: var(--text-secondary);
    font-size: 14px;
    font-weight: 600;
    flex-shrink: 0;
  }

  .upvote-badge.has-votes {
    background: var(--accent-light, #eef2ff);
    border-color: var(--accent-color, #6366f1);
    color: var(--accent-color, #6366f1);
  }

  .thread-title {
    flex: 1;
    font-weight: 600;
    color: var(--text-primary);
  }

  .thread-time {
    font-size: 14px;
    color: var(--text-secondary);
  }

  .empty {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  .empty p {
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .empty span {
    font-size: 14px;
  }

  /* Responsive */
  @media (max-width: 768px) {
    .thread-item {
      padding: 12px 16px;
      gap: 10px;
      flex-wrap: wrap;
    }

    .pin-badge {
      font-size: 10px;
      padding: 2px 6px;
    }

    .upvote-badge {
      min-width: 36px;
      padding: 4px 10px;
      font-size: 12px;
      order: 0;
    }

    .thread-title {
      font-size: 14px;
      flex-basis: calc(100% - 46px);
      order: 2;
    }

    .thread-time {
      font-size: 12px;
      order: 1;
    }

    .empty {
      padding: 32px 16px;
    }

    .empty p {
      font-size: 14px;
    }

    .empty span {
      font-size: 13px;
    }
  }

  @media (max-width: 480px) {
    .thread-item {
      padding: 10px 12px;
    }

    .thread-title {
      font-size: 13px;
    }

    .upvote-badge {
      min-width: 32px;
      padding: 4px 8px;
      font-size: 11px;
    }
  }
</style>