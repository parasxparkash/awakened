<script>
  import { auth } from '$lib/auth';
  import { theme } from '$lib/stores';
  import { goto } from '$app/navigation';
  
  // Redirect to home if already logged in
  $: if ($auth.user && $auth.session) {
    goto('/');
  }
</script>

<svelte:head>
  <title>Welcome - AWAKEND</title>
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
      <h2>Welcome</h2>
      
      <p class="description">Choose an option to continue</p>

      <div class="auth-options">
        <a href="/auth/login" class="auth-option-btn primary">
          Sign In
        </a>
        <a href="/auth/signup" class="auth-option-btn secondary">
          Create Account
        </a>
      </div>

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
    margin-bottom: 28px;
  }

  .auth-options {
    display: flex;
    flex-direction: column;
    gap: 14px;
  }

  .auth-option-btn {
    width: 100%;
    padding: 14px;
    border-radius: 0;
    font-size: 15px;
    font-weight: 600;
    cursor: pointer;
    transition: all 0.2s;
    display: flex;
    align-items: center;
    justify-content: center;
    text-decoration: none;
  }

  .auth-option-btn.primary {
    background: var(--btn-bg, #ffffff);
    color: var(--btn-text, #000000);
    border: none;
  }

  .auth-option-btn.secondary {
    background: transparent;
    color: var(--text-primary, #e7e9ea);
    border: 1px solid var(--border-color, #2f3336);
  }

  .auth-option-btn.primary:hover {
    opacity: 0.9;
    text-decoration: none;
  }

  .auth-option-btn.secondary:hover {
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
      margin-bottom: 24px;
    }

    .auth-option-btn {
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
