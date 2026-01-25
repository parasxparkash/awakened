<script>
  import { createEventDispatcher } from 'svelte';
  import { supabase } from '$lib/supabase';
  import { auth, isAuthenticated, currentUser, canPost, remainingPosts, POST_LIMIT, MAX_CONTENT_LENGTH } from '$lib/stores';
  import { generateSecureTripcode } from '$lib/crypto';
  import { sanitizeText } from '$lib/sanitize';

  export let threadId;
  export let isSensitive = false;
  export let parentPostId = null;
  export let parentDepth = 0;
  export let replyingToAuthor = null;
  export let compact = false;
  
  const dispatch = createEventDispatcher();
  
  let text = '';
  let trip = '';
  let submitting = false;
  let error = '';

  // Reactive validation for content length
  $: isContentTooLong = text.length > MAX_CONTENT_LENGTH;
  $: remainingChars = MAX_CONTENT_LENGTH - text.length;

  const submit = async () => {
    if (!text.trim()) return;
    
    // Check authentication
    if (!$isAuthenticated || !$currentUser) {
      error = 'You must be signed in to post';
      return;
    }
    
    // Check if banned (client-side check for UX, server will also check)
    if ($currentUser.is_banned) {
      error = 'Your account has been banned';
      return;
    }

    // Check content length
    if (text.length > MAX_CONTENT_LENGTH) {
      error = `Content exceeds maximum length of ${MAX_CONTENT_LENGTH.toLocaleString()} characters`;
      return;
    }
    
    // Sanitize content before submitting
    const sanitizedContent = sanitizeText(text.trim());
    if (sanitizedContent.length === 0) {
      error = 'Content cannot be empty after sanitization';
      return;
    }
    
    submitting = true;
    error = '';

    try {
      const tripcode = trip ? await generateSecureTripcode(trip) : null;
      
      // Use server-side function with rate limiting for non-sensitive posts
      if (isSensitive) {
        // For sensitive posts, still use pending_posts table
        const postData = {
          thread_id: threadId,
          content: sanitizedContent,
          anon_hash: $currentUser.anon_hash,
          tripcode: tripcode,
          user_id: $currentUser.id,
          parent_post_id: parentPostId,
          depth: parentPostId ? parentDepth + 1 : 0
        };
        
        const { error: insertError } = await supabase.from('pending_posts').insert(postData);
        if (insertError) throw insertError;
      } else {
        // Use server-side function with rate limiting and validation
        const { data: newPost, error: insertError } = await supabase.rpc('create_post_with_limit', {
          p_thread_id: threadId,
          p_content: sanitizedContent,
          p_parent_post_id: parentPostId || null,
          p_tripcode: tripcode,
          p_daily_limit: POST_LIMIT
        });

        if (insertError) {
          // Handle specific error messages from server
          if (insertError.message.includes('limit exceeded') || 
              insertError.message.includes('banned') ||
              insertError.message.includes('Daily post limit')) {
            error = insertError.message;
          } else if (insertError.message.includes('Content exceeds')) {
            error = insertError.message;
          } else if (insertError.message.includes('empty')) {
            error = 'Content cannot be empty';
          } else {
            error = 'Failed to post. Please try again.';
          }
          throw insertError;
        }
        
        // Dispatch event for parent component to handle new reply
        if (parentPostId && newPost) {
          dispatch('reply', { 
            post: { 
              ...newPost, 
              username: $currentUser.username 
            } 
          });
        } else if (newPost) {
          dispatch('post', { post: newPost });
        }
      }

      // Refresh auth to get updated post count
      await auth.refresh();

      text = '';
      trip = '';
      
      // If this was a reply, dispatch cancel to close the reply form
      if (parentPostId) {
        dispatch('cancel');
      }
    } catch (err) {
      // Error message already set above if it's a known error
      if (!error) {
        error = 'Failed to post. Please try again.';
      }
      console.error('Post error:', err);
    } finally {
      submitting = false;
    }
  };
</script>

<div class="composer-container" class:compact class:is-reply={parentPostId}>
  {#if !$isAuthenticated}
    <div class="auth-required">
      <p>{parentPostId ? 'Sign in to reply' : 'Sign in to post in this thread'}</p>
      <a href="/auth" class="sign-in-btn">Sign In</a>
    </div>
  {:else if $currentUser?.is_banned}
    <div class="banned-notice">
      <p>Your account has been banned and cannot post.</p>
    </div>
  {:else}
    <div class="composer">
      <div class="composer-form">
        {#if replyingToAuthor}
          <div class="reply-context">
            <span>Replying to</span>
            <span class="reply-to-author">Anon-{replyingToAuthor}</span>
            <button class="cancel-reply-btn" on:click={() => dispatch('cancel')}>Cancel</button>
          </div>
        {/if}
        
        {#if error}
          <div class="error-notice">{error}</div>
        {/if}
        
        {#if !compact}
          <div class="post-limit-info">
            <span class="limit-badge" class:warning={$remainingPosts <= 3} class:danger={$remainingPosts === 0}>
              {$remainingPosts} / {POST_LIMIT} posts remaining today
            </span>
          </div>

          <input
            bind:value={trip}
            placeholder="Tripcode (optional)"
            class="tripcode-input"
            disabled={submitting || !$canPost}
          />
        {/if}
        
        <textarea
          bind:value={text}
          rows={compact ? 2 : 3}
          placeholder={$canPost ? (parentPostId ? "Write a reply..." : "Share your thoughts...") : "Daily post limit reached"}
          class="content-input"
          disabled={submitting || !$canPost}
        />
        
        <div class="composer-footer">
          <div class="footer-left">
            {#if isSensitive && !compact}
              <span class="sensitive-badge">Moderated</span>
            {/if}
            {#if !compact}
              <span class="char-count" class:over-limit={isContentTooLong}>
                {text.length.toLocaleString()} / {MAX_CONTENT_LENGTH.toLocaleString()}
                {#if isContentTooLong}
                  <span class="over-limit-warning">({Math.abs(remainingChars).toLocaleString()} over limit)</span>
                {/if}
              </span>
            {/if}
          </div>
          <div class="footer-right">
            {#if parentPostId}
              <button 
                class="cancel-btn"
                on:click={() => dispatch('cancel')}
              >
                Cancel
              </button>
            {/if}
            <button 
              on:click={submit} 
              class="submit-btn"
              disabled={submitting || !text.trim() || !$canPost || isContentTooLong}
            >
              {#if submitting}
                {parentPostId ? 'Replying...' : 'Posting...'}
              {:else}
                {parentPostId ? 'Reply' : 'Post'}
              {/if}
            </button>
          </div>
        </div>
      </div>
    </div>
  {/if}
</div>

<style>
  .composer-container {
    border-top: 1px solid var(--border-color);
  }

  .composer-container.compact {
    border-top: none;
  }

  .composer-container.is-reply {
    background: var(--bg-secondary);
    border-radius: 8px;
    margin-top: 8px;
  }

  .auth-required, .banned-notice {
    text-align: center;
    padding: 24px 20px;
  }

  .compact .auth-required {
    padding: 12px;
  }

  .auth-required p, .banned-notice p {
    color: var(--text-secondary);
    margin-bottom: 12px;
    font-size: 14px;
  }

  .banned-notice {
    background: rgba(239, 68, 68, 0.1);
    color: #ef4444;
  }

  .sign-in-btn {
    display: inline-block;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 8px 20px;
    border-radius: 0;
    font-weight: 600;
    font-size: 14px;
  }

  .sign-in-btn:hover {
    opacity: 0.9;
    text-decoration: none;
  }

  .composer {
    display: flex;
    gap: 12px;
    padding: 16px 20px;
  }

  .compact .composer {
    padding: 12px;
  }

  .reply-context {
    display: flex;
    align-items: center;
    gap: 8px;
    padding: 8px 0;
    font-size: 14px;
    color: var(--text-secondary);
    border-bottom: 1px solid var(--border-color);
    margin-bottom: 8px;
  }

  .reply-to-author {
    color: var(--accent-color);
    font-weight: 600;
  }

  .cancel-reply-btn {
    margin-left: auto;
    background: none;
    border: none;
    color: var(--text-secondary);
    font-size: 14px;
    cursor: pointer;
    padding: 4px 8px;
  }

  .cancel-reply-btn:hover {
    color: var(--text-primary);
  }


  .composer-form {
    flex: 1;
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  .error-notice {
    background: rgba(239, 68, 68, 0.1);
    border: 1px solid rgba(239, 68, 68, 0.3);
    color: #ef4444;
    padding: 10px 14px;
    border-radius: 8px;
    font-size: 14px;
  }

  .post-limit-info {
    margin-bottom: 4px;
  }

  .limit-badge {
    display: inline-block;
    padding: 4px 10px;
    background: rgba(255, 255, 255, 0.1);
    border: 1px solid rgba(255, 255, 255, 0.2);
    color: var(--text-secondary);
    border-radius: 12px;
    font-size: 14px;
    font-weight: 500;
  }

  .limit-badge.warning {
    background: rgba(245, 158, 11, 0.1);
    border-color: rgba(245, 158, 11, 0.3);
    color: #f59e0b;
  }

  .limit-badge.danger {
    background: rgba(239, 68, 68, 0.1);
    border-color: rgba(239, 68, 68, 0.3);
    color: #ef4444;
  }

  .tripcode-input {
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    padding: 8px 12px;
    color: var(--text-primary);
    font-size: 14px;
    outline: none;
  }

  .tripcode-input:focus {
    border-color: var(--text-primary);
  }

  .tripcode-input:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .content-input {
    background: transparent;
    border: none;
    color: var(--text-primary);
    font-size: 14px;
    resize: none;
    outline: none;
    padding: 8px 0;
  }

  .content-input:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .composer-footer {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding-top: 12px;
    border-top: 1px solid var(--border-color);
  }

  .compact .composer-footer {
    padding-top: 8px;
    border-top: none;
  }

  .footer-left {
    display: flex;
    align-items: center;
    gap: 12px;
  }

  .footer-right {
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .cancel-btn {
    background: transparent;
    color: var(--text-secondary);
    border: 1px solid var(--border-color);
    padding: 8px 16px;
    border-radius: 0;
    font-weight: 600;
    font-size: 14px;
    cursor: pointer;
    transition: all 0.2s;
  }

  .cancel-btn:hover {
    background: var(--bg-hover);
    color: var(--text-primary);
  }

  .sensitive-badge {
    font-size: 14px;
    color: var(--text-secondary);
    padding: 4px 8px;
    background: var(--bg-secondary);
    border-radius: 4px;
  }

  .char-count {
    font-size: 14px;
    color: var(--text-secondary);
  }

  .char-count.over-limit {
    color: #ef4444;
    font-weight: 600;
  }

  .over-limit-warning {
    font-weight: 700;
  }

  .submit-btn {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    border: none;
    padding: 8px 20px;
    border-radius: 0;
    font-weight: 600;
    font-size: 14px;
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

  /* =====================
     RESPONSIVE STYLES
     ===================== */
  @media (max-width: 768px) {
    .composer {
      padding: 12px 16px;
      gap: 10px;
    }

    .auth-required, .banned-notice {
      padding: 20px 16px;
    }

    .auth-required p, .banned-notice p {
      font-size: 13px;
    }

    .sign-in-btn {
      padding: 10px 18px;
    }

    .composer-avatar {
      width: 36px;
      height: 36px;
      font-size: 14px;
    }

    .composer-form {
      gap: 6px;
    }

    .error-notice {
      padding: 8px 12px;
      font-size: 12px;
    }

    .limit-badge {
      font-size: 10px;
      padding: 3px 8px;
    }

    .tripcode-input {
      padding: 8px 10px;
      font-size: 14px;
    }

    .content-input {
      font-size: 16px; /* Prevents iOS zoom */
    }

    .composer-footer {
      flex-wrap: wrap;
      gap: 10px;
      padding-top: 10px;
    }

    .footer-left {
      gap: 8px;
      flex: 1;
      min-width: 0;
    }

    .sensitive-badge {
      font-size: 11px;
      padding: 3px 6px;
    }

    .char-count {
      font-size: 11px;
    }

    .submit-btn {
      padding: 10px 18px;
    }
  }

  @media (max-width: 480px) {
    .composer {
      padding: 10px 12px;
    }

    .composer-avatar {
      width: 32px;
      height: 32px;
      font-size: 12px;
    }

    .composer-footer {
      flex-direction: column;
      align-items: stretch;
    }

    .footer-left {
      justify-content: space-between;
    }

    .submit-btn {
      width: 100%;
    }
  }
</style>
