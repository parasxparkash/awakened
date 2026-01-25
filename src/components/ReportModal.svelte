<script>
  import { createEventDispatcher } from 'svelte';
  import { supabase } from '$lib/supabase';
  import { currentUser } from '$lib/stores';
  import { sanitizeText } from '$lib/sanitize';

  export let post;
  
  const dispatch = createEventDispatcher();
  
  let reason = '';
  let selectedReason = '';
  let submitting = false;
  let success = false;
  let error = '';

  const reportReasons = [
    'Spam or advertising',
    'Harassment or bullying',
    'Hate speech',
    'Misinformation',
    'Inappropriate content',
    'Other'
  ];

  async function submitReport() {
    if (!selectedReason) {
      error = 'Please select a reason';
      return;
    }
    
    if (selectedReason === 'Other' && !reason.trim()) {
      error = 'Please provide details';
      return;
    }

    submitting = true;
    error = '';

    try {
      const reportReason = selectedReason === 'Other' 
        ? reason.trim() 
        : selectedReason;

      // Create report
      const { error: reportError } = await supabase
        .from('reports')
        .insert({
          post_id: post.id,
          reporter_id: $currentUser?.id || null,
          reason: reportReason,
          status: 'pending'
        });

      if (reportError) throw reportError;

      // Mark post as reported
      await supabase
        .from('posts')
        .update({ is_reported: true })
        .eq('id', post.id);

      success = true;
      
      // Close after showing success
      setTimeout(() => {
        dispatch('close');
      }, 1500);
      
    } catch (err) {
      error = 'Failed to submit report. Please try again.';
      console.error('Report error:', err);
    } finally {
      submitting = false;
    }
  }

  function close() {
    dispatch('close');
  }

  function handleBackdropClick(e) {
    if (e.target === e.currentTarget) {
      close();
    }
  }

  function handleKeydown(e) {
    if (e.key === 'Escape') {
      close();
    }
  }
</script>

<svelte:window on:keydown={handleKeydown} />

<div class="modal-backdrop" on:click={handleBackdropClick}>
  <div class="modal">
    <div class="modal-header">
      <h2>Report Post</h2>
      <button class="close-btn" on:click={close}>×</button>
    </div>

    {#if success}
      <div class="success-content">
        <div class="success-icon">✓</div>
        <p>Report submitted successfully</p>
        <span>Thank you for helping keep our community safe.</span>
      </div>
    {:else}
      <div class="modal-content">
        <div class="post-preview">
          <span class="preview-label">Reporting:</span>
          <p class="preview-content">{sanitizeText(post.content.slice(0, 100))}{post.content.length > 100 ? '...' : ''}</p>
        </div>

        {#if error}
          <div class="error-notice">{error}</div>
        {/if}

        <div class="form-section">
          <label class="section-label">Why are you reporting this post?</label>
          
          <div class="reason-options">
            {#each reportReasons as r}
              <label class="reason-option">
                <input 
                  type="radio" 
                  bind:group={selectedReason} 
                  value={r}
                  disabled={submitting}
                />
                <span class="reason-text">{r}</span>
              </label>
            {/each}
          </div>
        </div>

        {#if selectedReason === 'Other'}
          <div class="form-section">
            <label class="section-label">Please provide details</label>
            <textarea
              bind:value={reason}
              placeholder="Describe the issue..."
              rows="3"
              disabled={submitting}
            ></textarea>
          </div>
        {/if}
      </div>

      <div class="modal-footer">
        <button class="cancel-btn" on:click={close} disabled={submitting}>
          Cancel
        </button>
        <button 
          class="submit-btn" 
          on:click={submitReport}
          disabled={submitting || !selectedReason}
        >
          {submitting ? 'Submitting...' : 'Submit Report'}
        </button>
      </div>
    {/if}
  </div>
</div>

<style>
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
    background: var(--bg-secondary, #16181c);
    border: 1px solid var(--border-color, #2f3336);
    border-radius: 16px;
    width: 100%;
    max-width: 480px;
    max-height: 90vh;
    overflow-y: auto;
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
    color: var(--text-primary, #e7e9ea);
    margin: 0;
  }

  .close-btn {
    background: none;
    border: none;
    color: var(--text-secondary, #71767b);
    font-size: 24px;
    cursor: pointer;
    padding: 0;
    width: 32px;
    height: 32px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 50%;
    transition: background 0.2s;
  }

  .close-btn:hover {
    background: var(--bg-hover, #080808);
  }

  .modal-content {
    padding: 20px;
  }

  .post-preview {
    background: var(--bg-primary, #000);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    padding: 12px;
    margin-bottom: 16px;
  }

  .preview-label {
    display: block;
    font-size: 12px;
    color: var(--text-secondary);
    margin-bottom: 4px;
  }

  .preview-content {
    color: var(--text-primary);
    font-size: 14px;
    margin: 0;
    line-height: 1.4;
  }

  .error-notice {
    background: rgba(239, 68, 68, 0.1);
    border: 1px solid rgba(239, 68, 68, 0.3);
    color: #ef4444;
    padding: 10px 14px;
    border-radius: 8px;
    margin-bottom: 16px;
    font-size: 13px;
  }

  .form-section {
    margin-bottom: 16px;
  }

  .section-label {
    display: block;
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 12px;
  }

  .reason-options {
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  .reason-option {
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 10px 12px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    cursor: pointer;
    transition: border-color 0.2s;
  }

  .reason-option:hover {
    border-color: var(--text-primary);
  }

  .reason-option input {
    accent-color: var(--text-primary);
  }

  .reason-option input:disabled {
    opacity: 0.5;
  }

  .reason-text {
    color: var(--text-primary);
    font-size: 14px;
  }

  textarea {
    width: 100%;
    padding: 12px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    color: var(--text-primary);
    font-size: 14px;
    resize: vertical;
  }

  textarea:focus {
    outline: none;
    border-color: var(--text-primary);
  }

  textarea:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .modal-footer {
    display: flex;
    justify-content: flex-end;
    gap: 12px;
    padding: 16px 20px;
    border-top: 1px solid var(--border-color);
  }

  .cancel-btn {
    background: transparent;
    border: 1px solid var(--border-color);
    color: var(--text-primary);
    padding: 10px 20px;
    border-radius: 0;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    transition: all 0.2s;
  }

  .cancel-btn:hover:not(:disabled) {
    background: var(--bg-hover);
  }

  .cancel-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .submit-btn {
    background: #ef4444;
    border: none;
    color: #fff;
    padding: 10px 20px;
    border-radius: 0;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    transition: opacity 0.2s;
  }

  .submit-btn:hover:not(:disabled) {
    opacity: 0.9;
  }

  .submit-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .success-content {
    padding: 48px 20px;
    text-align: center;
  }

  .success-icon {
    width: 64px;
    height: 64px;
    background: rgba(16, 185, 129, 0.2);
    border: 2px solid #10b981;
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 32px;
    color: #10b981;
    margin: 0 auto 16px;
  }

  .success-content p {
    font-size: 18px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .success-content span {
    font-size: 14px;
    color: var(--text-secondary);
  }

  /* Responsive */
  @media (max-width: 768px) {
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

    .post-preview {
      padding: 10px;
    }

    .preview-content {
      font-size: 13px;
    }

    .section-label {
      font-size: 13px;
      margin-bottom: 10px;
    }

    .reason-option {
      padding: 10px;
      gap: 8px;
    }

    .reason-text {
      font-size: 13px;
    }

    textarea {
      padding: 10px;
      font-size: 16px; /* Prevents iOS zoom */
    }

    .modal-footer {
      padding: 14px 16px;
      gap: 10px;
    }

    .cancel-btn, .submit-btn {
      padding: 12px 18px;
      flex: 1;
    }

    .success-content {
      padding: 32px 16px;
    }

    .success-icon {
      width: 56px;
      height: 56px;
      font-size: 28px;
    }

    .success-content p {
      font-size: 16px;
    }

    .success-content span {
      font-size: 13px;
    }
  }

  @media (max-width: 480px) {
    .modal-backdrop {
      padding: 0;
    }

    .modal {
      max-width: 100%;
      max-height: 100vh;
      border-radius: 0;
      min-height: 100vh;
    }

    .modal-footer {
      flex-direction: column;
    }
  }
</style>
