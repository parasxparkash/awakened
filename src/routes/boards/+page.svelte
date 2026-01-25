<script>
  import BoardList from '$components/BoardList.svelte';
</script>

<div class="boards-page">
  <div class="page-header">
    <h1>Boards</h1>
    <p>Find your tribe</p>
  </div>
  <BoardList />
</div>

<style>
  .boards-page {
    min-height: 100%;
    background: var(--bg-primary);
  }

  .page-header {
    padding: 20px;
    border-bottom: 1px solid var(--border-color);
    background: var(--bg-primary);
  }

  .page-header h1 {
    font-size: 24px;
    font-weight: 700;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .page-header p {
    color: var(--text-secondary);
    font-size: 14px;
  }

  /* Responsive */
  @media (max-width: 768px) {
    .page-header {
      padding: 16px;
    }

    .page-header h1 {
      font-size: 20px;
    }

    .page-header p {
      font-size: 13px;
    }
  }

  @media (max-width: 480px) {
    .page-header {
      padding: 12px;
    }

    .page-header h1 {
      font-size: 18px;
    }
  }
</style>