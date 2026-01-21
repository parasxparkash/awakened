<script>
  import { supabase } from '$lib/supabase';
  import { isAuthenticated, currentUser, activeConversation } from '$lib/stores';
  import { onMount } from 'svelte';
  import { goto } from '$app/navigation';

  export let params;

  // Starseed types lookup
  const STARSEED_TYPES = {
    pleiadian: { name: 'Pleiadian', description: 'Healers and nurturers from the Pleiades' },
    sirian: { name: 'Sirian', description: 'Wisdom keepers from Sirius' },
    arcturian: { name: 'Arcturian', description: 'Advanced healers from Arcturus' },
    andromedan: { name: 'Andromedan', description: 'Freedom seekers from Andromeda' },
    lyran: { name: 'Lyran', description: 'Ancient souls from Lyra' },
    orion: { name: 'Orion', description: 'Truth seekers from Orion' },
    mintakan: { name: 'Mintakan', description: 'Lightworkers from Mintaka' },
    avian: { name: 'Avian', description: 'Bird-like beings of higher consciousness' },
    feline: { name: 'Feline', description: 'Lion beings of strength and protection' },
    unknown: { name: 'Still Discovering', description: 'On the journey of self-discovery' }
  };

  let user = null;
  let loading = true;
  let error = null;
  let startingConversation = false;

  onMount(async () => {
    await loadUserProfile();
  });

  const loadUserProfile = async () => {
    loading = true;
    error = null;

    const { data, error: fetchError } = await supabase
      .from('users')
      .select('id, username, anon_hash, starseed_type, interests, bio, show_starseed_type, show_interests, created_at, post_count')
      .eq('username', params.username)
      .single();

    if (fetchError || !data) {
      error = 'User not found';
      loading = false;
      return;
    }

    user = data;
    loading = false;
  };

  const startConversation = async () => {
    if (!$isAuthenticated || !$currentUser) {
      goto('/auth/login');
      return;
    }

    if (user.id === $currentUser.id) {
      return; // Can't message yourself
    }

    startingConversation = true;

    try {
      // Check if conversation already exists
      const myHash = $currentUser.anon_hash;
      const theirHash = user.anon_hash;

      // Query for existing conversation - check both participant orderings
      const { data: conversations } = await supabase
        .from('conversations')
        .select('id, participant_1, participant_2')
        .or(`participant_1.eq.${myHash},participant_1.eq.${theirHash}`)
        .or(`participant_2.eq.${myHash},participant_2.eq.${theirHash}`);

      // Find a conversation where both participants are present
      const existing = conversations?.find(c => 
        (c.participant_1 === myHash && c.participant_2 === theirHash) ||
        (c.participant_1 === theirHash && c.participant_2 === myHash)
      );

      if (existing) {
        // Open existing conversation
        activeConversation.set({
          id: existing.id,
          participant_1: existing.participant_1,
          participant_2: existing.participant_2,
          recipientHash: theirHash,
          recipientUsername: user.username
        });
      } else {
        // Create new conversation
        const { data: newConv, error: convError } = await supabase
          .from('conversations')
          .insert({
            participant_1: myHash,
            participant_2: theirHash
          })
          .select()
          .single();

        if (convError) throw convError;

        activeConversation.set({
          id: newConv.id,
          participant_1: myHash,
          participant_2: theirHash,
          recipientHash: theirHash,
          recipientUsername: user.username
        });
      }

      // Navigate to home where the chat will open
      goto('/');
    } catch (err) {
      console.error('Failed to start conversation:', err);
      alert('Failed to start conversation. Please try again.');
    } finally {
      startingConversation = false;
    }
  };

  const isOwnProfile = () => {
    return $isAuthenticated && $currentUser?.username === params.username;
  };
</script>

<svelte:head>
  <title>@{params.username} - Awakend</title>
</svelte:head>

<div class="user-profile-page">
  {#if loading}
    <div class="loading-state">
      <p>Loading profile...</p>
    </div>
  {:else if error}
    <div class="error-state">
      <p>{error}</p>
      <a href="/" class="back-link">Go back home</a>
    </div>
  {:else if user}
    <div class="profile-card">
      <!-- Profile Header -->
      <div class="profile-header">
        <div class="profile-avatar">{user.username.charAt(0).toUpperCase()}</div>
        <div class="profile-info">
          <h1>@{user.username}</h1>
          <span class="member-since">Member since {new Date(user.created_at).toLocaleDateString()}</span>
          <span class="post-count">{user.post_count || 0} posts</span>
        </div>
      </div>

      <!-- Starseed Type -->
      {#if user.show_starseed_type && user.starseed_type && STARSEED_TYPES[user.starseed_type]}
        <div class="profile-section">
          <h3>Starseed Origin</h3>
          <div class="starseed-badge">
            <span class="starseed-name">{STARSEED_TYPES[user.starseed_type].name}</span>
            <span class="starseed-desc">{STARSEED_TYPES[user.starseed_type].description}</span>
          </div>
        </div>
      {/if}

      <!-- Bio -->
      {#if user.bio}
        <div class="profile-section">
          <h3>About</h3>
          <p class="bio-text">{user.bio}</p>
        </div>
      {/if}

      <!-- Interests -->
      {#if user.show_interests && user.interests && user.interests.length > 0}
        <div class="profile-section">
          <h3>Interests</h3>
          <div class="interests-list">
            {#each user.interests as interest}
              <span class="interest-tag">{interest}</span>
            {/each}
          </div>
        </div>
      {/if}

      <!-- Actions -->
      <div class="profile-actions">
        {#if isOwnProfile()}
          <a href="/profile" class="action-btn edit-btn">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <path d="M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7"></path>
              <path d="M18.5 2.5a2.121 2.121 0 0 1 3 3L12 15l-4 1 1-4 9.5-9.5z"></path>
            </svg>
            Edit Profile
          </a>
          <a href="/profile" class="action-btn settings-btn">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <circle cx="12" cy="12" r="3"></circle>
              <path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 0 1 0 2.83 2 2 0 0 1-2.83 0l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-2 2 2 2 0 0 1-2-2v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 0 1-2.83 0 2 2 0 0 1 0-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1-2-2 2 2 0 0 1 2-2h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 0 1 0-2.83 2 2 0 0 1 2.83 0l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 2-2 2 2 0 0 1 2 2v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 0 1 2.83 0 2 2 0 0 1 0 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 0 1 2 2 2 2 0 0 1-2 2h-.09a1.65 1.65 0 0 0-1.51 1z"></path>
            </svg>
            Settings
          </a>
        {:else if $isAuthenticated}
          <button 
            class="action-btn message-btn" 
            on:click={startConversation}
            disabled={startingConversation}
          >
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"></path>
            </svg>
            {startingConversation ? 'Opening...' : 'Message'}
          </button>
        {:else}
          <a href="/auth/login" class="action-btn message-btn">Sign in to message</a>
        {/if}
      </div>
    </div>
  {/if}
</div>

<style>
  .user-profile-page {
    min-height: 100%;
    max-width: 600px;
    margin: 0 auto;
    padding: 24px 20px;
  }

  .loading-state, .error-state {
    text-align: center;
    padding: 48px 20px;
    color: var(--text-secondary);
  }

  .error-state p {
    margin-bottom: 16px;
    font-size: 16px;
  }

  .back-link {
    color: var(--accent-color);
    font-size: 14px;
  }

  .profile-card {
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 12px;
    padding: 24px;
  }

  .profile-header {
    display: flex;
    align-items: center;
    gap: 16px;
    padding-bottom: 20px;
    border-bottom: 1px solid var(--border-color);
    margin-bottom: 20px;
  }

  .profile-avatar {
    width: 80px;
    height: 80px;
    background: var(--btn-bg, #fff);
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 700;
    font-size: 32px;
    color: var(--btn-text, #000);
    flex-shrink: 0;
  }

  .profile-info {
    display: flex;
    flex-direction: column;
    gap: 4px;
  }

  .profile-info h1 {
    font-size: 24px;
    font-weight: 700;
    color: var(--text-primary);
    margin: 0;
  }

  .member-since {
    font-size: 13px;
    color: var(--text-secondary);
  }

  .post-count {
    font-size: 13px;
    color: var(--text-secondary);
  }

  .profile-section {
    margin-bottom: 20px;
    padding-bottom: 20px;
    border-bottom: 1px solid var(--border-color);
  }

  .profile-section:last-of-type {
    border-bottom: none;
    margin-bottom: 0;
    padding-bottom: 0;
  }

  .profile-section h3 {
    font-size: 14px;
    font-weight: 600;
    color: var(--text-secondary);
    margin-bottom: 12px;
    text-transform: uppercase;
    letter-spacing: 0.5px;
  }

  .starseed-badge {
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    padding: 12px 16px;
  }

  .starseed-name {
    display: block;
    font-weight: 600;
    font-size: 15px;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .starseed-desc {
    font-size: 13px;
    color: var(--text-secondary);
  }

  .bio-text {
    font-size: 14px;
    line-height: 1.6;
    color: var(--text-primary);
    white-space: pre-wrap;
  }

  .interests-list {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
  }

  .interest-tag {
    padding: 6px 12px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 16px;
    font-size: 13px;
    color: var(--text-secondary);
  }

  .profile-actions {
    margin-top: 24px;
    padding-top: 20px;
    border-top: 1px solid var(--border-color);
    display: flex;
    gap: 12px;
  }

  .action-btn {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    gap: 8px;
    padding: 12px 24px;
    font-size: 14px;
    font-weight: 600;
    border-radius: 8px;
    cursor: pointer;
    transition: all 0.2s;
    text-decoration: none;
  }

  .message-btn {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    border: none;
  }

  .message-btn:hover:not(:disabled) {
    opacity: 0.9;
  }

  .message-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .edit-btn {
    background: transparent;
    border: 1px solid var(--border-color);
    color: var(--text-primary);
  }

  .edit-btn:hover {
    background: var(--bg-hover);
  }

  .settings-btn {
    background: transparent;
    border: 1px solid var(--border-color);
    color: var(--text-secondary);
  }

  .settings-btn:hover {
    background: var(--bg-hover);
    color: var(--text-primary);
  }

  /* Responsive */
  @media (max-width: 768px) {
    .user-profile-page {
      padding: 16px;
    }

    .profile-card {
      padding: 20px;
    }

    .profile-avatar {
      width: 64px;
      height: 64px;
      font-size: 26px;
    }

    .profile-info h1 {
      font-size: 20px;
    }

    .profile-actions {
      flex-direction: column;
    }

    .action-btn {
      width: 100%;
    }
  }
</style>
