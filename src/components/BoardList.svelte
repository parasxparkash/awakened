<script>
  import { supabase } from '$lib/supabase';
  import { goto } from '$app/navigation';
  
  let boards = [];
  let searchQuery = '';
  let sortBy = 'members'; // 'members', 'name', 'newest'

  supabase.from('boards').select('*, member_count').then(({ data }) => {
    boards = data || [];
  });

  const formatCount = (count) => {
    if (!count) return '0';
    if (count >= 1000) return (count / 1000).toFixed(1) + 'k';
    return count.toString();
  };

  const formatDate = (date) => {
    return new Date(date).toLocaleDateString('en-US', { 
      month: 'short', 
      day: 'numeric', 
      year: 'numeric' 
    });
  };

  $: filteredBoards = boards
    .filter(b => 
      b.slug.toLowerCase().includes(searchQuery.toLowerCase()) ||
      (b.description && b.description.toLowerCase().includes(searchQuery.toLowerCase()))
    )
    .sort((a, b) => {
      if (sortBy === 'members') return (b.member_count || 0) - (a.member_count || 0);
      if (sortBy === 'name') return a.slug.localeCompare(b.slug);
      if (sortBy === 'newest') return new Date(b.created_at) - new Date(a.created_at);
      return 0;
    });

  const navigateToBoard = (slug) => {
    goto(`/b/${slug}`);
  };
</script>

<div class="boards-container">
  <!-- Search and Filter Bar -->
  <div class="controls-bar">
    <div class="search-box">
      <svg class="search-icon" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
        <circle cx="11" cy="11" r="8"></circle>
        <path d="m21 21-4.35-4.35"></path>
      </svg>
      <input 
        type="text" 
        placeholder="Search communities..." 
        bind:value={searchQuery}
        class="search-input"
      />
    </div>
    <div class="sort-controls">
      <span class="sort-label">Sort by:</span>
      <select bind:value={sortBy} class="sort-select">
        <option value="members">Most Members</option>
        <option value="name">Name (A-Z)</option>
        <option value="newest">Newest</option>
      </select>
    </div>
  </div>

  <!-- Results count -->
  <div class="results-info">
    <span>{filteredBoards.length} {filteredBoards.length === 1 ? 'community' : 'communities'} found</span>
  </div>

  <!-- Table View -->
  <div class="table-wrapper">
    <table class="boards-table">
      <thead>
        <tr>
          <th class="th-name">Community</th>
          <th class="th-desc">Description</th>
          <th class="th-members">Members</th>
          <th class="th-created">Created</th>
          <th class="th-action"></th>
        </tr>
      </thead>
      <tbody>
        {#each filteredBoards as b}
          <tr class="board-row" on:click={() => navigateToBoard(b.slug)}>
            <td class="td-name">
              <div class="board-name-cell">
                <div class="board-avatar">{b.slug.charAt(0).toUpperCase()}</div>
                <span class="board-slug">/{b.slug}/</span>
              </div>
            </td>
            <td class="td-desc">
              <span class="board-desc">{b.description || 'No description'}</span>
            </td>
            <td class="td-members">
              <span class="member-count">{formatCount(b.member_count)}</span>
            </td>
            <td class="td-created">
              <span class="created-date">{formatDate(b.created_at)}</span>
            </td>
            <td class="td-action">
              <a href={`/b/${b.slug}`} class="visit-btn" on:click|stopPropagation>
                Visit
                <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                  <path d="m9 18 6-6-6-6"></path>
                </svg>
              </a>
            </td>
          </tr>
        {:else}
          <tr>
            <td colspan="5" class="empty-row">
              <div class="empty">
                <p>No communities found</p>
              </div>
            </td>
          </tr>
        {/each}
      </tbody>
    </table>
  </div>
</div>

<style>
  .boards-container {
    padding: 0;
  }

  /* Controls Bar */
  .controls-bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 16px;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
    background: var(--bg-secondary);
  }

  .search-box {
    position: relative;
    flex: 1;
    max-width: 300px;
  }

  .search-icon {
    position: absolute;
    left: 12px;
    top: 50%;
    transform: translateY(-50%);
    color: var(--text-secondary);
    pointer-events: none;
  }

  .search-input {
    width: 100%;
    padding: 10px 12px 10px 38px;
    font-size: 14px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    border-radius: 6px;
    outline: none;
    transition: border-color 0.2s;
  }

  .search-input::placeholder {
    color: var(--text-secondary);
  }

  .search-input:focus {
    border-color: var(--accent-color);
  }

  .sort-controls {
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .sort-label {
    font-size: 14px;
    color: var(--text-secondary);
  }

  .sort-select {
    padding: 8px 12px;
    font-size: 14px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    border-radius: 6px;
    cursor: pointer;
    outline: none;
  }

  .sort-select:focus {
    border-color: var(--accent-color);
  }

  /* Results Info */
  .results-info {
    padding: 10px 20px;
    font-size: 14px;
    color: var(--text-secondary);
    border-bottom: 1px solid var(--border-color);
  }

  /* Table Wrapper */
  .table-wrapper {
    overflow-x: auto;
  }

  .boards-table {
    width: 100%;
    border-collapse: collapse;
  }

  .boards-table th {
    text-align: left;
    padding: 12px 16px;
    font-size: 14px;
    font-weight: 600;
    text-transform: uppercase;
    letter-spacing: 0.5px;
    color: var(--text-secondary);
    background: var(--bg-secondary);
    border-bottom: 1px solid var(--border-color);
  }

  .boards-table td {
    padding: 14px 16px;
    border-bottom: 1px solid var(--border-color);
    vertical-align: middle;
  }

  .board-row {
    cursor: pointer;
    transition: background 0.2s;
  }

  .board-row:hover {
    background: var(--bg-hover);
  }

  .th-name {
    width: 20%;
    min-width: 150px;
  }

  .th-desc {
    width: 40%;
  }

  .th-members {
    width: 12%;
    min-width: 90px;
  }

  .th-created {
    width: 15%;
    min-width: 110px;
  }

  .th-action {
    width: 10%;
    min-width: 80px;
  }

  /* Board Name Cell */
  .board-name-cell {
    display: flex;
    align-items: center;
    gap: 12px;
  }

  .board-avatar {
    width: 36px;
    height: 36px;
    background: var(--btn-bg, #fff);
    border-radius: 8px;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 700;
    font-size: 14px;
    color: var(--btn-text, #000);
    flex-shrink: 0;
  }

  .board-slug {
    font-weight: 600;
    font-size: 14px;
    color: var(--text-primary);
  }

  .board-desc {
    font-size: 14px;
    color: var(--text-secondary);
    display: -webkit-box;
    -webkit-line-clamp: 2;
    -webkit-box-orient: vertical;
    overflow: hidden;
  }

  .member-count {
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
  }

  .created-date {
    font-size: 14px;
    color: var(--text-secondary);
  }

  .visit-btn {
    display: inline-flex;
    align-items: center;
    gap: 4px;
    padding: 6px 12px;
    font-size: 14px;
    font-weight: 600;
    color: var(--btn-text, #000);
    background: var(--btn-bg, #fff);
    border-radius: 4px;
    transition: opacity 0.2s;
  }

  .visit-btn:hover {
    opacity: 0.85;
    text-decoration: none;
  }

  .empty-row {
    text-align: center;
  }

  .empty {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  /* Responsive */
  @media (max-width: 768px) {
    .controls-bar {
      flex-direction: column;
      align-items: stretch;
      gap: 12px;
      padding: 12px 16px;
    }

    .search-box {
      max-width: none;
    }

    .sort-controls {
      justify-content: space-between;
    }

    .boards-table th,
    .boards-table td {
      padding: 10px 12px;
    }

    .th-desc,
    .td-desc,
    .th-created,
    .td-created {
      display: none;
    }

    .th-name {
      width: 50%;
    }

    .th-members {
      width: 25%;
    }

    .th-action {
      width: 25%;
    }

    .board-avatar {
      width: 32px;
      height: 32px;
      font-size: 12px;
    }

    .board-slug {
      font-size: 13px;
    }

    .results-info {
      padding: 8px 16px;
    }
  }

  @media (max-width: 480px) {
    .controls-bar {
      padding: 10px 12px;
    }

    .search-input {
      padding: 8px 10px 8px 34px;
      font-size: 12px;
    }

    .sort-select {
      padding: 6px 10px;
      font-size: 11px;
    }

    .boards-table th,
    .boards-table td {
      padding: 8px 10px;
    }

    .board-name-cell {
      gap: 8px;
    }

    .board-avatar {
      width: 28px;
      height: 28px;
      font-size: 11px;
      border-radius: 6px;
    }

    .board-slug {
      font-size: 12px;
    }

    .member-count {
      font-size: 12px;
    }

    .visit-btn {
      padding: 5px 10px;
      font-size: 11px;
    }

    .empty {
      padding: 32px 12px;
    }
  }
</style>