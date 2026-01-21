<script>
  import { theme } from '$lib/stores';
  import { onMount } from 'svelte';

  // Load theme from localStorage on mount
  onMount(() => {
    const savedTheme = localStorage.getItem('awakend-theme');
    if (savedTheme) theme.set(savedTheme);
  });

  // Save theme preference when it changes
  $: if (typeof localStorage !== 'undefined') {
    localStorage.setItem('awakend-theme', $theme);
  }
</script>

<div class="auth-layout" class:light={$theme === 'light'} class:dark={$theme === 'dark'}>
  <slot />
</div>

<style>
  /* CSS Variables for theming */
  .auth-layout {
    min-height: 100vh;
  }

  .auth-layout.dark {
    --bg-primary: #000000;
    --bg-secondary: #16181c;
    --bg-hover: #080808;
    --bg-active: #1d1f23;
    --text-primary: #e7e9ea;
    --text-secondary: #71767b;
    --border-color: #2f3336;
    --accent-color: #e7e9ea;
    --btn-bg: #ffffff;
    --btn-text: #000000;
  }

  .auth-layout.light {
    --bg-primary: #ffffff;
    --bg-secondary: #f7f9f9;
    --bg-hover: #f0f2f2;
    --bg-active: #e8eaeb;
    --text-primary: #0f1419;
    --text-secondary: #536471;
    --border-color: #eff3f4;
    --accent-color: #0f1419;
    --btn-bg: #000000;
    --btn-text: #ffffff;
  }

  .auth-layout {
    background: var(--bg-primary);
    color: var(--text-primary);
  }
</style>
