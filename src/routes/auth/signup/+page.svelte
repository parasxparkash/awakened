<script>
  import { auth } from '$lib/auth';
  import { theme } from '$lib/stores';
  import { goto } from '$app/navigation';
  
  let email = '';
  let username = '';
  let password = '';
  let confirmPassword = '';
  let loading = false;
  let error = '';
  let message = '';
  
  $: if ($auth.user && $auth.session) {
    goto('/');
  }

  const handleSubmit = async () => {
    error = '';
    message = '';
    
    if (!email.trim() || !password) {
      error = 'Please fill in all required fields';
      return;
    }
    
    if (password !== confirmPassword) {
      error = 'Passwords do not match';
      return;
    }
    
    if (password.length < 8) {
      error = 'Password must be at least 8 characters';
      return;
    }
    
    if (username) {
      if (username.length < 3 || username.length > 20) {
        error = 'Username must be 3-20 characters';
        return;
      }
      if (!/^[a-zA-Z0-9_]+$/.test(username)) {
        error = 'Username can only contain letters, numbers, and underscores';
        return;
      }
    }
    
    loading = true;
    
    try {
      const result = await auth.signup(email, password, username || undefined);
      
      if (!result.success) {
        error = result.error || 'An error occurred';
      } else if (result.error) {
        // Success but with a message (e.g., email confirmation)
        message = result.error;
      }
    } catch (err) {
      error = 'An unexpected error occurred';
    } finally {
      loading = false;
    }
  };
</script>

<svelte:head>
  <title>Create Account - AWAKEND</title>
</svelte:head>

<div class="auth-page">
  <!-- Theme Toggle -->
  <button class="theme-toggle" on:click={() => theme.toggle()} title="Toggle theme">
    {$theme === 'dark' ? '◐' : '◑'}
  </button>

  <div class="auth-container">
    <div class="auth-header">
      <a href="/" class="logo">AWAKEND</a>
      <p class="tagline">Join the awakened community</p>
    </div>

    <div class="auth-card">
      <h2>Create Account</h2>
      
      {#if error}
        <div class="error-message">{error}</div>
      {/if}
      
      {#if message}
        <div class="success-message">{message}</div>
      {/if}
      
      {#if $auth.error}
        <div class="error-message">{$auth.error}</div>
      {/if}

      <form on:submit|preventDefault={handleSubmit}>
        <div class="form-group">
          <label for="email">Email <span class="required">*</span></label>
          <input 
            type="email" 
            id="email" 
            bind:value={email}
            placeholder="Enter your email"
            autocomplete="email"
            disabled={loading}
          />
        </div>

        <div class="form-group">
          <label for="password">Password <span class="required">*</span></label>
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
          <label for="confirmPassword">Confirm Password <span class="required">*</span></label>
          <input 
            type="password" 
            id="confirmPassword" 
            bind:value={confirmPassword}
            placeholder="Confirm your password"
            autocomplete="new-password"
            disabled={loading}
          />
        </div>

        <div class="form-group">
          <label for="username">Username <span class="optional">(optional)</span></label>
          <input 
            type="text" 
            id="username" 
            bind:value={username}
            placeholder="Choose a username"
            autocomplete="username"
            disabled={loading}
          />
          <span class="hint">If not provided, one will be generated from your email</span>
        </div>

        <button type="submit" class="submit-btn" disabled={loading}>
          {#if loading}
            <span class="spinner"></span>
          {:else}
            Create Account
          {/if}
        </button>
      </form>

      <div class="divider">
        <span>or</span>
      </div>

      <a href="/auth/login" class="secondary-btn">
        Sign In to Existing Account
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
    border-radius: 0;
    padding: 36px;
  }

  .auth-card h2 {
    font-size: 22px;
    font-weight: 700;
    color: var(--text-primary, #e7e9ea);
    margin-bottom: 24px;
    text-align: center;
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

  .required {
    color: #ef4444;
  }

  .optional {
    color: var(--text-secondary, #71767b);
    font-weight: 400;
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

  .hint {
    display: block;
    font-size: 11px;
    color: var(--text-secondary, #71767b);
    margin-top: 6px;
  }

  .submit-btn {
    width: 100%;
    padding: 14px;
    background: var(--btn-bg, #ffffff);
    color: var(--btn-text, #000000);
    border: none;
    border-radius: 0;
    font-size: 15px;
    font-weight: 600;
    cursor: pointer;
    transition: opacity 0.2s;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 8px;
  }

  .submit-btn:hover:not(:disabled) {
    opacity: 0.9;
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
