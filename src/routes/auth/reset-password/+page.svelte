<script>
  import { auth } from '$lib/auth';
  import { theme } from '$lib/stores';
  import { goto } from '$app/navigation';
  import { onMount } from 'svelte';
  
  let password = '';
  let confirmPassword = '';
  let loading = false;
  let error = '';
  let message = '';
  let isValidToken = false;

  onMount(() => {
    // Check if we have a valid recovery token in the URL hash
    // Supabase adds the token as a hash fragment
    const hash = window.location.hash;
    if (hash && hash.includes('type=recovery')) {
      isValidToken = true;
    }
  });

  const handleSubmit = async () => {
    error = '';
    message = '';
    
    if (!password) {
      error = 'Please enter a new password';
      return;
    }
    
    if (password.length < 8) {
      error = 'Password must be at least 8 characters';
      return;
    }
    
    if (password !== confirmPassword) {
      error = 'Passwords do not match';
      return;
    }
    
    loading = true;
    
    try {
      const result = await auth.updatePassword(password);
      if (result.success) {
        message = 'Password updated successfully! Redirecting to login...';
        setTimeout(() => {
          goto('/auth/login');
        }, 2000);
      } else {
        error = result.error || 'An error occurred';
      }
    } catch (err) {
      error = 'An unexpected error occurred';
    } finally {
      loading = false;
    }
  };
</script>

<svelte:head>
  <title>Reset Password - AWAKEND</title>
</svelte:head>

<div class="auth-page">
  <!-- Theme Toggle -->
  <button class="theme-toggle" on:click={() => theme.toggle()} title="Toggle theme">
    {$theme === 'dark' ? '◐' : '◑'}
  </button>

  <div class="auth-container">
    <div class="auth-header">
      <a href="/" class="logo">AWAKEND</a>
      <p class="tagline">Set your new password</p>
    </div>

    <div class="auth-card">
      <h2>Reset Password</h2>
      
      {#if !isValidToken}
        <div class="error-message">
          Invalid or expired reset link. Please request a new password reset.
        </div>
        <a href="/auth/forgot-password" class="submit-btn">
          Request New Reset Link
        </a>
      {:else}
        <p class="description">
          Enter your new password below.
        </p>
        
        {#if error}
          <div class="error-message">{error}</div>
        {/if}
        
        {#if message}
          <div class="success-message">{message}</div>
        {/if}

        <form on:submit|preventDefault={handleSubmit}>
          <div class="form-group">
            <label for="password">New Password</label>
            <input 
              type="password" 
              id="password" 
              bind:value={password}
              placeholder="At least 8 characters"
              autocomplete="new-password"
              disabled={loading}
            />
          </div>

          <div class="form-group">
            <label for="confirmPassword">Confirm Password</label>
            <input 
              type="password" 
              id="confirmPassword" 
              bind:value={confirmPassword}
              placeholder="Confirm your new password"
              autocomplete="new-password"
              disabled={loading}
            />
          </div>

          <button type="submit" class="submit-btn" disabled={loading}>
            {#if loading}
              <span class="spinner"></span>
            {:else}
              Update Password
            {/if}
          </button>
        </form>
      {/if}

      <div class="divider">
        <span>or</span>
      </div>

      <a href="/auth/login" class="secondary-btn">
        Back to Sign In
      </a>
    </div>

    <div class="back-link">
      <a href="/">← Back to Home</a>
    </div>
  </div>
</div>

<style>
  .auth-page {
    min-height: 100vh;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 20px;
    background: var(--bg-primary, #000);
    position: relative;
  }

  .theme-toggle {
    position: absolute;
    top: 20px;
    right: 20px;
    background: none;
    border: 1px solid var(--border-color, #2f3336);
    color: var(--text-primary, #e7e9ea);
    width: 40px;
    height: 40px;
    border-radius: 50%;
    cursor: pointer;
    font-size: 16px;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: background 0.2s, border-color 0.2s;
  }

  .theme-toggle:hover {
    background: var(--bg-hover, #080808);
    border-color: var(--accent-color, #e7e9ea);
  }

  .auth-container {
    width: 100%;
    max-width: 420px;
  }

  .auth-header {
    text-align: center;
    margin-bottom: 32px;
  }

  .logo {
    font-size: 28px;
    font-weight: 700;
    letter-spacing: 4px;
    color: var(--text-primary, #e7e9ea);
    display: block;
    margin-bottom: 12px;
  }

  .logo:hover {
    text-decoration: none;
    opacity: 0.9;
  }

  .tagline {
    color: var(--text-secondary, #71767b);
    font-size: 14px;
  }

  .auth-card {
    background: var(--bg-secondary, #16181c);
    border: 1px solid var(--border-color, #2f3336);
    border-radius: 16px;
    padding: 36px;
  }

  .auth-card h2 {
    font-size: 22px;
    font-weight: 700;
    color: var(--text-primary, #e7e9ea);
    margin-bottom: 12px;
    text-align: center;
  }

  .description {
    color: var(--text-secondary, #71767b);
    font-size: 14px;
    text-align: center;
    margin-bottom: 24px;
    line-height: 1.5;
  }

  .error-message {
    background: rgba(239, 68, 68, 0.1);
    border: 1px solid rgba(239, 68, 68, 0.3);
    color: #ef4444;
    padding: 12px;
    border-radius: 0;
    margin-bottom: 16px;
    font-size: 13px;
  }

  .success-message {
    background: rgba(34, 197, 94, 0.1);
    border: 1px solid rgba(34, 197, 94, 0.3);
    color: #22c55e;
    padding: 12px;
    border-radius: 0;
    margin-bottom: 16px;
    font-size: 13px;
  }

  .form-group {
    margin-bottom: 20px;
  }

  .form-group label {
    display: block;
    color: var(--text-primary, #e7e9ea);
    font-size: 13px;
    font-weight: 500;
    margin-bottom: 8px;
  }

  .form-group input {
    width: 100%;
    padding: 14px 16px;
    background: var(--bg-primary, #000);
    border: 1px solid var(--border-color, #2f3336);
    border-radius: 0;
    color: var(--text-primary, #e7e9ea);
    font-size: 15px;
    transition: border-color 0.2s;
  }

  .form-group input:focus {
    outline: none;
    border-color: var(--text-primary, #e7e9ea);
  }

  .form-group input:disabled {
    opacity: 0.6;
    cursor: not-allowed;
  }

  .form-group input::placeholder {
    color: var(--text-secondary, #71767b);
  }

  .submit-btn {
    width: 100%;
    padding: 14px;
    background: var(--btn-bg, #ffffff);
    color: var(--btn-text, #000000);
    border: none;
    border-radius: 8px;
    font-size: 15px;
    font-weight: 600;
    cursor: pointer;
    transition: opacity 0.2s;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 8px;
    text-decoration: none;
  }

  .submit-btn:hover:not(:disabled) {
    opacity: 0.9;
    text-decoration: none;
  }

  .submit-btn:disabled {
    opacity: 0.6;
    cursor: not-allowed;
  }

  .spinner {
    width: 20px;
    height: 20px;
    border: 2px solid rgba(0, 0, 0, 0.3);
    border-top-color: #000;
    border-radius: 50%;
    animation: spin 0.8s linear infinite;
  }

  @keyframes spin {
    to { transform: rotate(360deg); }
  }

  .divider {
    display: flex;
    align-items: center;
    gap: 16px;
    margin: 24px 0;
  }

  .divider::before,
  .divider::after {
    content: '';
    flex: 1;
    height: 1px;
    background: var(--border-color, #2f3336);
  }

  .divider span {
    color: var(--text-secondary, #71767b);
    font-size: 12px;
    text-transform: uppercase;
    letter-spacing: 1px;
  }

  .secondary-btn {
    display: block;
    width: 100%;
    padding: 14px;
    background: transparent;
    color: var(--text-primary, #e7e9ea);
    border: 1px solid var(--border-color, #2f3336);
    border-radius: 0;
    font-size: 15px;
    font-weight: 600;
    text-align: center;
    transition: background 0.2s, border-color 0.2s;
  }

  .secondary-btn:hover {
    background: var(--bg-hover, #080808);
    border-color: var(--text-primary, #e7e9ea);
    text-decoration: none;
  }

  .back-link {
    text-align: center;
    margin-top: 24px;
  }

  .back-link a {
    color: var(--text-secondary, #71767b);
    font-size: 13px;
    transition: color 0.2s;
  }

  .back-link a:hover {
    color: var(--text-primary, #e7e9ea);
    text-decoration: none;
  }

  /* Responsive */
  @media (max-width: 768px) {
    .auth-page {
      padding: 16px;
      align-items: flex-start;
      padding-top: 80px;
    }

    .theme-toggle {
      top: 16px;
      right: 16px;
      width: 36px;
      height: 36px;
      font-size: 14px;
    }

    .auth-container {
      max-width: 100%;
    }

    .auth-header {
      margin-bottom: 24px;
    }

    .logo {
      font-size: 24px;
      letter-spacing: 3px;
    }

    .tagline {
      font-size: 13px;
    }

    .auth-card {
      padding: 28px 24px;
      border-radius: 0;
    }

    .auth-card h2 {
      font-size: 20px;
      margin-bottom: 10px;
    }

    .description {
      font-size: 13px;
      margin-bottom: 20px;
    }

    .form-group {
      margin-bottom: 18px;
    }

    .form-group input {
      padding: 12px 14px;
      font-size: 16px;
    }

    .submit-btn,
    .secondary-btn {
      padding: 12px;
      font-size: 14px;
    }
  }

  @media (max-width: 480px) {
    .auth-page {
      padding: 12px;
      padding-top: 70px;
    }

    .theme-toggle {
      top: 12px;
      right: 12px;
    }

    .logo {
      font-size: 22px;
      letter-spacing: 2px;
    }

    .auth-card {
      padding: 24px 20px;
    }

    .auth-card h2 {
      font-size: 18px;
    }
  }
</style>
