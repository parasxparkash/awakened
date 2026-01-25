<script>
  import { supabase } from '$lib/supabase';
  import { isAuthenticated, currentUser } from '$lib/stores';
  
  let boards = [];
  let searchQuery = '';
  let sortBy = 'members'; // 'members', 'name', 'newest'
  let canCreateBoard = true;
  let checkingCanCreate = false;

  supabase.from('boards').select('*, member_count').then(({ data }) => {
    boards = data || [];
  });

  // Check if user can create a board
  $: if ($isAuthenticated && $currentUser?.id) {
    checkCanCreateBoard();
  } else {
    canCreateBoard = true; // Allow non-authenticated users to see the button (will redirect to login)
  }

  async function checkCanCreateBoard() {
    if (checkingCanCreate) return;
    checkingCanCreate = true;
    try {
      const { data } = await supabase.rpc('can_user_create_board');
      canCreateBoard = !!data;
    } catch (err) {
      console.error('Error checking if user can create board:', err);
      canCreateBoard = true; // Default to allowing if check fails
    } finally {
      checkingCanCreate = false;
    }
  }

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
        placeholder="Search boards..." 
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
      <a href={$isAuthenticated ? "/boards/create" : "/auth/login"} class="create-board-link">
        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <line x1="12" y1="5" x2="12" y2="19"></line>
          <line x1="5" y1="12" x2="19" y2="12"></line>
        </svg>
        Create Board
      </a>
  </div>

  <!-- Results count -->
  <div class="results-info">
    <span>{filteredBoards.length} {filteredBoards.length === 1 ? 'board' : 'boards'} found</span>
  </div>

  <!-- Table View -->
  <div class="table-wrapper">
    <table class="boards-table">
      <thead>
        <tr>
          <th class="th-name">Board</th>
          <th class="th-desc">Description</th>
          <th class="th-members">Members</th>
          <th class="th-created">Created</th>
        </tr>
      </thead>
      <tbody>
        {#each filteredBoards as b}
          <tr class="board-row">
            <td class="td-name">
              <div class="board-name-cell">
                <a href={`/b/${b.slug}`} class="board-slug">/{b.slug}/</a>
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
          </tr>
        {:else}
          <tr>
            <td colspan="4" class="empty-row">
              <div class="empty">
                <p>No boards found</p>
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
    background: var(--bg-primary);
  }

  /* Controls Bar */
  .controls-bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 16px;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
    background: var(--bg-primary);
  }

  .search-box {
    position: relative;
    flex: 1;
    max-width: 300px;
  }

  .search-icon {
    position: absolute;
    left: 10px;
    top: 50%;
    transform: translateY(-50%);
    color: var(--text-secondary);
    pointer-events: none;
    z-index: 1;
  }

  .search-input {
    width: 100%;
    padding: 10px 12px 10px 36px;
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

  .create-board-link {
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 8px 14px;
    font-size: 14px;
    font-weight: 600;
    color: #ffffff;
    background: #000000;
    border: 1px solid #000000;
    border-radius: 6px;
    text-decoration: none;
    transition: all 0.2s;
  }

  .create-board-link:hover {
    background: #1f1f1f;
    border-color: #1f1f1f;
    color: #ffffff;
    text-decoration: none;
  }

  .create-board-link svg {
    flex-shrink: 0;
  }

  .create-board-disabled {
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 8px 14px;
    font-size: 14px;
    font-weight: 600;
    color: var(--text-secondary);
    background: transparent;
    border: 1px solid var(--border-color);
    border-radius: 6px;
    opacity: 0.5;
    cursor: not-allowed;
  }

  .create-board-disabled svg {
    flex-shrink: 0;
  }

  /* Results Info */
  .results-info {
    padding: 10px 20px;
    font-size: 14px;
    color: var(--text-secondary);
    border-bottom: 1px solid var(--border-color);
    background: var(--bg-primary);
  }

  /* Table Wrapper */
  .table-wrapper {
    overflow-x: auto;
    background: var(--bg-primary);
  }

  .boards-table {
    width: 100%;
    border-collapse: collapse;
    background: var(--bg-primary);
  }

  .boards-table th {
    text-align: left;
    padding: 12px 16px;
    font-size: 14px;
    font-weight: 600;
    text-transform: uppercase;
    letter-spacing: 0.5px;
    color: var(--text-secondary);
    background: var(--bg-primary);
    border-bottom: 1px solid var(--border-color);
  }

  .boards-table td {
    padding: 14px 16px;
    border-bottom: 1px solid var(--border-color);
    vertical-align: middle;
    background: var(--bg-primary);
  }

  .board-row {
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

  /* Board Name Cell */
  .board-name-cell {
    display: flex;
    align-items: center;
    gap: 12px;
  }


  .board-slug {
    font-weight: 600;
    font-size: 14px;
    color: var(--text-primary);
    text-decoration: none;
    transition: color 0.2s;
  }

  .board-slug:hover {
    color: var(--accent-color);
    text-decoration: underline;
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

  .empty-row {
    text-align: center;
  }

  .empty {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
    background: var(--bg-primary);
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
      width: 50%;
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
      padding: 8px 10px 8px 32px;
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


    .board-slug {
      font-size: 12px;
    }

    .member-count {
      font-size: 12px;
    }

    .empty {
      padding: 32px 12px;
    }
  }
</style>