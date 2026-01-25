<script>
  import { supabase } from '$lib/supabase';
  import { isAuthenticated, currentUser } from '$lib/stores';
  import { goto } from '$app/navigation';

  let name = '';
  let details = '';
  let isSensitive = false;
  let memberUsername = '';
  let membersToAdd = [];
  let error = '';
  let submitting = false;
  let canCreate = true;
  let createdBoard = null; // { id, slug } after success

  // Check if user can create a board (one per user)
  $: if ($isAuthenticated && $currentUser?.id) {
    checkCanCreate();
  }

  async function checkCanCreate() {
    const { data } = await supabase.rpc('can_user_create_board');
    canCreate = !!data;
  }

  function addMember() {
    const u = memberUsername.trim().toLowerCase().replace(/^@/, '');
    if (!u) return;
    if (membersToAdd.includes(u)) return;
    membersToAdd = [...membersToAdd, u];
    memberUsername = '';
  }

  function removeMember(u) {
    membersToAdd = membersToAdd.filter((x) => x !== u);
  }

  async function submit() {
    const slug = name.trim().toLowerCase().replace(/\s+/g, '-').replace(/[^a-z0-9-_]/g, '');
    if (!slug) {
      error = 'Please enter a board name.';
      return;
    }
    if (!$isAuthenticated || !$currentUser?.id) {
      goto('/auth/login');
      return;
    }
    if (!canCreate) {
      error = 'You have already created a board. Each user can only create one.';
      return;
    }

    error = '';
    submitting = true;

    try {
      const { data: boardId, error: createErr } = await supabase.rpc('create_board', {
        board_slug: slug,
        board_description: details.trim() || null,
        board_sensitive: isSensitive
      });

      if (createErr) {
        error = createErr.message || 'Failed to create board.';
        submitting = false;
        return;
      }

      // Add members by username
      const added = [];
      const failed = [];
      for (const u of membersToAdd) {
        const { error: addErr } = await supabase.rpc('add_board_member_by_username', {
          p_username: u,
          p_board_id: boardId
        });
        if (addErr) failed.push(u);
        else added.push(u);
      }

      const { data: board } = await supabase.from('boards').select('id, slug').eq('id', boardId).single();
      createdBoard = board ? { id: board.id, slug: board.slug } : { id: boardId, slug };
      if (failed.length) {
        error = `Board created. Some members could not be added: ${failed.join(', ')}. They may not exist or already be members.`;
      }
    } catch (e) {
      console.error(e);
      error = e?.message || 'Something went wrong. Please try again.';
    } finally {
      submitting = false;
    }
  }

  function copyInviteLink() {
    if (!createdBoard?.slug) return;
    const url = typeof window !== 'undefined' ? `${window.location.origin}/b/${createdBoard.slug}` : '';
    navigator.clipboard?.writeText(url).then(() => {
      copied = true;
      setTimeout(() => (copied = false), 2000);
    });
  }

  let copied = false;
</script>

<svelte:head>
  <title>Create Board – AWAKEND</title>
</svelte:head>

<div class="create-board-page">
  {#if !$isAuthenticated}
    <div class="auth-required">
      <p>Sign in to create a board.</p>
      <a href="/auth/login" class="auth-btn">Sign In</a>
    </div>
  {:else if createdBoard}
    <div class="success-panel">
      <h2>Board created</h2>
      <p>Your board <strong>/{createdBoard.slug}/</strong> is ready.</p>
      <div class="invite-section">
        <label for="invite-link">Invite link</label>
        <div class="invite-row">
          <input id="invite-link" type="text" readonly value={typeof window !== 'undefined' ? `${window.location.origin}/b/${createdBoard.slug}` : ''} />
          <button type="button" class="copy-btn" on:click={copyInviteLink}>
            {copied ? 'Copied!' : 'Copy'}
          </button>
        </div>
        <span class="invite-hint">Share this link so others can join the board.</span>
      </div>
      <div class="success-actions">
        <a href="/b/{createdBoard.slug}" class="primary-btn">Go to board</a>
        <a href="/boards" class="secondary-btn">Browse boards</a>
      </div>
      {#if error}
        <p class="form-error">{error}</p>
      {/if}
    </div>
  {:else}
    <div class="page-header">
      <h1>Create Board</h1>
      <p>Name your board, add a description, and invite members by username.</p>
    </div>

    <form class="create-form" on:submit|preventDefault={submit}>
      {#if error}
        <p class="form-error">{error}</p>
      {/if}

      <div class="field">
        <label for="name">Board name</label>
        <input id="name" type="text" bind:value={name} placeholder="e.g. awakening" maxlength="64" disabled={submitting} />
        <span class="hint">URL will be /{name.trim().toLowerCase().replace(/\s+/g, '-').replace(/[^a-z0-9-_]/g, '') || 'slug'}/</span>
      </div>

      <div class="field">
        <label for="details">Details</label>
        <textarea id="details" bind:value={details} placeholder="Short description of your board..." rows="3" disabled={submitting}></textarea>
      </div>

      <div class="field checkbox-field">
        <label>
          <input type="checkbox" bind:checked={isSensitive} disabled={submitting} />
          Sensitive content (posts require moderator approval)
        </label>
      </div>

      <div class="field">
        <label for="member-username">Add members by username</label>
        <div class="add-member-row">
          <input
            id="member-username"
            type="text"
            bind:value={memberUsername}
            placeholder="username (no @)"
            disabled={submitting}
            on:keydown={(e) => e.key === 'Enter' && (e.preventDefault(), addMember())}
          />
          <button type="button" class="add-btn" on:click={addMember} disabled={submitting}>Add</button>
        </div>
        {#if membersToAdd.length > 0}
          <ul class="members-preview">
            {#each membersToAdd as u}
              <li>
                <span>@{u}</span>
                <button type="button" class="remove-member" on:click={() => removeMember(u)} disabled={submitting} aria-label="Remove">×</button>
              </li>
            {/each}
          </ul>
        {/if}
        <span class="hint">They’ll be added when you create the board. You can also share the board link after creation.</span>
      </div>

      <div class="form-actions">
        <button type="submit" class="primary-btn" disabled={submitting}>
          {submitting ? 'Creating…' : 'Create board'}
        </button>
        <a href="/boards" class="secondary-btn">Cancel</a>
      </div>
    </form>
  {/if}
</div>

<style>
  .create-board-page {
    max-width: 560px;
    margin: 0 auto;
    padding: 24px 20px;
  }

  .limit-reached {
    text-align: center;
    padding: 48px 20px;
  }

  .limit-reached h2 {
    font-size: 20px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0 0 12px 0;
  }

  .limit-reached p {
    color: var(--text-secondary);
    margin-bottom: 24px;
  }

  .limit-actions {
    display: flex;
    gap: 12px;
    justify-content: center;
  }

  .auth-required {
    text-align: center;
    padding: 48px 20px;
  }

  .auth-required p {
    color: var(--text-secondary);
    margin-bottom: 16px;
  }

  .auth-btn {
    display: inline-block;
    background: var(--btn-bg);
    color: var(--btn-text);
    padding: 10px 20px;
    font-weight: 600;
    text-decoration: none;
    transition: opacity 0.2s;
  }

  .auth-btn:hover {
    opacity: 0.9;
  }

  .page-header {
    margin-bottom: 24px;
  }

  .page-header h1 {
    font-size: 22px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0 0 8px 0;
  }

  .page-header p {
    color: var(--text-secondary);
    font-size: 14px;
    margin: 0;
  }

  .create-form {
    display: flex;
    flex-direction: column;
    gap: 20px;
  }

  .form-error {
    color: #ef4444;
    font-size: 14px;
    margin: 0;
    padding: 10px 12px;
    background: rgba(239, 68, 68, 0.1);
    border: 1px solid rgba(239, 68, 68, 0.3);
  }

  .field {
    display: flex;
    flex-direction: column;
    gap: 6px;
  }

  .field label {
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
  }

  .field input[type='text'],
  .field textarea {
    padding: 10px 12px;
    font-size: 14px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    outline: none;
    transition: border-color 0.2s;
  }

  .field input:focus,
  .field textarea:focus {
    border-color: var(--accent-color);
  }

  .field textarea {
    resize: vertical;
    min-height: 72px;
  }

  .hint,
  .invite-hint {
    font-size: 12px;
    color: var(--text-secondary);
  }

  .checkbox-field label {
    display: flex;
    align-items: center;
    gap: 10px;
    font-weight: 500;
    cursor: pointer;
  }

  .checkbox-field input[type='checkbox'] {
    width: 18px;
    height: 18px;
  }

  .add-member-row {
    display: flex;
    gap: 8px;
  }

  .add-member-row input {
    flex: 1;
  }

  .add-btn {
    padding: 10px 16px;
    font-size: 14px;
    font-weight: 600;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    cursor: pointer;
    transition: all 0.2s;
  }

  .add-btn:hover:not(:disabled) {
    border-color: var(--accent-color);
    color: var(--accent-color);
  }

  .add-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .members-preview {
    list-style: none;
    margin: 0;
    padding: 0;
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
  }

  .members-preview li {
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 6px 10px;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    font-size: 13px;
    color: var(--text-primary);
  }

  .remove-member {
    background: none;
    border: none;
    color: var(--text-secondary);
    font-size: 16px;
    cursor: pointer;
    padding: 0 2px;
    line-height: 1;
    transition: color 0.2s;
  }

  .remove-member:hover {
    color: #ef4444;
  }

  .form-actions {
    display: flex;
    gap: 12px;
    align-items: center;
    margin-top: 8px;
  }

  .primary-btn {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    padding: 10px 20px;
    font-size: 14px;
    font-weight: 600;
    background: var(--btn-bg);
    color: var(--btn-text);
    border: none;
    cursor: pointer;
    transition: opacity 0.2s;
    text-decoration: none;
  }

  .primary-btn:hover:not(:disabled) {
    opacity: 0.9;
  }

  .primary-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .secondary-btn {
    padding: 10px 16px;
    font-size: 14px;
    font-weight: 500;
    color: var(--text-secondary);
    background: transparent;
    border: 1px solid var(--border-color);
    text-decoration: none;
    transition: all 0.2s;
  }

  .secondary-btn:hover {
    color: var(--text-primary);
    border-color: var(--accent-color);
  }

  .success-panel {
    padding: 32px 0;
  }

  .success-panel h2 {
    font-size: 20px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0 0 8px 0;
  }

  .success-panel > p {
    color: var(--text-secondary);
    margin-bottom: 24px;
  }

  .invite-section {
    margin-bottom: 24px;
  }

  .invite-section label {
    display: block;
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 8px;
  }

  .invite-row {
    display: flex;
    gap: 8px;
  }

  .invite-row input {
    flex: 1;
    padding: 10px 12px;
    font-size: 14px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    outline: none;
  }

  .copy-btn {
    padding: 10px 16px;
    font-size: 14px;
    font-weight: 600;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    cursor: pointer;
    transition: all 0.2s;
  }

  .copy-btn:hover {
    border-color: var(--accent-color);
    color: var(--accent-color);
  }

  .invite-hint {
    display: block;
    margin-top: 8px;
  }

  .success-actions {
    display: flex;
    gap: 12px;
    margin-top: 24px;
  }
</style>
