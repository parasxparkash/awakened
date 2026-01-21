<script>
  import { supabase } from '$lib/supabase';
  import { auth, isAuthenticated, currentUser } from '$lib/stores';
  import { goto } from '$app/navigation';
  import { onMount } from 'svelte';
  import { theme } from '$lib/stores';

  // Starseed types
  const STARSEED_TYPES = [
    { id: 'pleiadian', name: 'Pleiadian' },
    { id: 'sirian', name: 'Sirian' },
    { id: 'arcturian', name: 'Arcturian' },
    { id: 'andromedan', name: 'Andromedan' },
    { id: 'lyran', name: 'Lyran' },
    { id: 'orion', name: 'Orion' },
    { id: 'mintakan', name: 'Mintakan' },
    { id: 'avian', name: 'Avian' },
    { id: 'feline', name: 'Feline' },
    { id: 'draconian', name: 'Draconian' },
    { id: 'venusian', name: 'Venusian' },
    { id: 'martian', name: 'Martian' },
    { id: 'alpha_centaurian', name: 'Alpha Centaurian' },
    { id: 'hadarian', name: 'Hadarian' },
    { id: 'polarian', name: 'Polarian' },
    { id: 'blueprinter', name: 'Blue Ray / Blueprinter' },
    { id: 'rainbow', name: 'Rainbow Starseed' },
    { id: 'crystal', name: 'Crystal Child' },
    { id: 'indigo', name: 'Indigo Child' },
    { id: 'unknown', name: 'Still Discovering' }
  ];

  // Custom starseed type
  let customStarseedType = '';
  let showCustomInput = false;

  // Interests - expanded list
  const INTERESTS = [
    'Meditation', 'Energy Healing', 'Astral Projection', 'Lucid Dreaming',
    'Channeling', 'Crystal Work', 'Sound Healing', 'Reiki',
    'Tarot', 'Astrology', 'Numerology', 'Sacred Geometry',
    'Chakras', 'Kundalini', 'Past Lives', 'Akashic Records',
    'Plant Medicine', 'Breathwork', 'Yoga', 'Quantum Healing',
    'Remote Viewing', 'Telepathy', 'Clairvoyance', 'Mediumship',
    'Shamanism', 'Herbalism', 'Alchemy', 'Light Language',
    'DNA Activation', 'Merkaba', 'Pineal Gland', 'Third Eye',
    'Higher Self', 'Twin Flames', 'Soul Contracts', 'Starseeds',
    'Ascension', '5D Consciousness', 'Law of Attraction', 'Manifestation',
    'Shadow Work', 'Inner Child', 'Trauma Healing', 'Emotional Release',
    'Grounding', 'Protection', 'Aura Cleansing', 'Entity Removal',
    'Galactic History', 'Ancient Civilizations', 'Lemuria', 'Atlantis',
    'UFOs', 'ET Contact', 'Crop Circles', 'Sacred Sites'
  ];

  // Available interests (not yet selected)
  $: availableInterests = INTERESTS.filter(i => !profile.interests.includes(i));

  let loading = true;
  let saving = false;
  let message = '';
  let messageType = ''; // 'success' or 'error'

  // Profile data
  let profile = {
    starseed_type: '',
    interests: [],
    bio: '',
    show_starseed_type: true,
    show_interests: true
  };

  // Load profile on mount
  onMount(async () => {
    if (!$isAuthenticated) {
      goto('/auth/login');
      return;
    }

    await loadProfile();
  });

  const loadProfile = async () => {
    loading = true;
    
    const { data, error } = await supabase
      .from('users')
      .select('starseed_type, interests, bio, show_starseed_type, show_interests')
      .eq('id', $currentUser.id)
      .single();

    if (data) {
      profile = {
        starseed_type: data.starseed_type || '',
        interests: data.interests || [],
        bio: data.bio || '',
        show_starseed_type: data.show_starseed_type !== false,
        show_interests: data.show_interests !== false
      };
    }

    loading = false;
  };

  const saveProfile = async () => {
    saving = true;
    message = '';

    const { error } = await supabase
      .from('users')
      .update({
        starseed_type: profile.starseed_type,
        interests: profile.interests,
        bio: profile.bio,
        show_starseed_type: profile.show_starseed_type,
        show_interests: profile.show_interests
      })
      .eq('id', $currentUser.id);

    if (error) {
      message = 'Failed to save profile. Please try again.';
      messageType = 'error';
    } else {
      message = 'Profile saved successfully!';
      messageType = 'success';
      await auth.refresh();
    }

    saving = false;

    // Clear message after 3 seconds
    setTimeout(() => {
      message = '';
    }, 3000);
  };

  const addInterest = (interest) => {
    if (!profile.interests.includes(interest)) {
      profile.interests = [...profile.interests, interest];
    }
  };

  const removeInterest = (interest) => {
    profile.interests = profile.interests.filter(i => i !== interest);
  };

  const handleStarseedChange = (e) => {
    const value = e.target.value;
    if (value === 'custom') {
      showCustomInput = true;
      profile.starseed_type = '';
    } else {
      showCustomInput = false;
      customStarseedType = '';
      profile.starseed_type = value;
    }
  };

  const saveCustomStarseed = () => {
    if (customStarseedType.trim()) {
      profile.starseed_type = customStarseedType.trim();
      showCustomInput = false;
    }
  };

  const handleLogout = async () => {
    await auth.logout();
    goto('/');
  };
</script>

<svelte:head>
  <title>Profile Settings - Awakend</title>
</svelte:head>

<div class="profile-page">
  <div class="page-header">
    <h1>Profile Settings</h1>
  </div>

  {#if loading}
    <div class="loading">Loading your profile...</div>
  {:else if !$isAuthenticated}
    <div class="auth-required">
      <p>Please sign in to view your profile</p>
      <a href="/auth/login" class="btn-primary">Sign In</a>
    </div>
  {:else}
    <div class="profile-content">
      <!-- Profile Header -->
      <section class="profile-section">
        <div class="profile-header">
          <div class="profile-avatar">{$currentUser.username.charAt(0).toUpperCase()}</div>
          <div class="profile-identity">
            <h2>@{$currentUser.username}</h2>
            <span class="member-since">Member since {new Date($currentUser.created_at).toLocaleDateString()}</span>
          </div>
        </div>
      </section>

      <!-- Starseed Type -->
      <section class="profile-section">
        <h3>Your Starseed Origin</h3>
        <p class="section-desc">Select the starseed type you resonate with most</p>
        
        <div class="starseed-select-wrapper">
          <select 
            class="starseed-select"
            value={STARSEED_TYPES.find(t => t.id === profile.starseed_type) ? profile.starseed_type : (profile.starseed_type && !showCustomInput ? 'custom' : '')}
            on:change={handleStarseedChange}
          >
            <option value="">Select your origin...</option>
            {#each STARSEED_TYPES as type}
              <option value={type.id}>{type.name}</option>
            {/each}
            <option value="custom">Other (Custom)</option>
          </select>
        </div>

        {#if showCustomInput}
          <div class="custom-starseed-input">
            <input 
              type="text" 
              bind:value={customStarseedType}
              placeholder="Enter your starseed origin..."
              maxlength="50"
              on:keydown={(e) => e.key === 'Enter' && saveCustomStarseed()}
            />
            <button class="custom-save-btn" on:click={saveCustomStarseed}>Save</button>
          </div>
        {/if}

        {#if profile.starseed_type && !showCustomInput}
          <div class="selected-starseed">
            <span class="selected-label">Selected:</span>
            <span class="selected-value">
              {STARSEED_TYPES.find(t => t.id === profile.starseed_type)?.name || profile.starseed_type}
            </span>
          </div>
        {/if}

        <label class="toggle-option">
          <input type="checkbox" bind:checked={profile.show_starseed_type} />
          <span>Show starseed type on my profile</span>
        </label>
      </section>

      <!-- Interests -->
      <section class="profile-section">
        <h3>Spiritual Interests</h3>
        <p class="section-desc">Select topics you're interested in</p>
        
        {#if profile.interests.length > 0}
          <div class="selected-interests">
            <span class="interests-label">Your interests ({profile.interests.length}):</span>
            <div class="selected-interests-list">
              {#each profile.interests as interest}
                <button 
                  class="interest-tag selected"
                  on:click={() => removeInterest(interest)}
                  title="Click to remove"
                >
                  {interest}
                  <span class="remove-x">×</span>
                </button>
              {/each}
            </div>
          </div>
        {/if}

        <div class="available-interests">
          <span class="interests-label">Add interests:</span>
          <div class="interests-scroll-container">
            {#each availableInterests as interest}
              <button 
                class="interest-tag"
                on:click={() => addInterest(interest)}
                title="Click to add"
              >
                {interest}
              </button>
            {/each}
          </div>
        </div>

        <label class="toggle-option">
          <input type="checkbox" bind:checked={profile.show_interests} />
          <span>Show interests on my profile</span>
        </label>
      </section>

      <!-- Bio -->
      <section class="profile-section">
        <h3>About You</h3>
        <p class="section-desc">Share a bit about your spiritual journey (optional)</p>
        
        <textarea 
          bind:value={profile.bio}
          placeholder="Tell others about your awakening journey, experiences, or what brings you here..."
          rows="4"
          maxlength="500"
        ></textarea>
        <span class="char-count">{profile.bio.length}/500</span>
      </section>

      <!-- Theme -->
      <section class="profile-section">
        <h3>Appearance</h3>
        <div class="theme-toggle-section">
          <span>Theme</span>
          <button class="theme-btn" on:click={() => theme.toggle()}>
            {$theme === 'dark' ? 'Dark Mode' : 'Light Mode'}
          </button>
        </div>
      </section>

      <!-- Save Button -->
      <div class="save-section">
        {#if message}
          <div class="message" class:success={messageType === 'success'} class:error={messageType === 'error'}>
            {message}
          </div>
        {/if}
        
        <button class="save-btn" on:click={saveProfile} disabled={saving}>
          {saving ? 'Saving...' : 'Save Profile'}
        </button>
      </div>

      <!-- Danger Zone -->
      <section class="profile-section danger-zone">
        <h3>Account</h3>
        <button class="logout-btn" on:click={handleLogout}>
          Sign Out
        </button>
      </section>
    </div>
  {/if}
</div>

<style>
  .profile-page {
    min-height: 100%;
    max-width: 600px;
    margin: 0 auto;
    padding: 0 20px;
  }

  .page-header {
    padding: 24px 0;
    border-bottom: 1px solid var(--border-color);
  }

  .page-header h1 {
    font-size: 24px;
    font-weight: 700;
    color: var(--text-primary);
  }

  .loading, .auth-required {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  .auth-required p {
    margin-bottom: 16px;
  }

  .btn-primary {
    display: inline-block;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    padding: 10px 24px;
    font-weight: 600;
    font-size: 14px;
  }

  .btn-primary:hover {
    opacity: 0.9;
    text-decoration: none;
  }

  .profile-content {
    padding: 24px 0;
  }

  .profile-section {
    margin-bottom: 32px;
    padding-bottom: 32px;
    border-bottom: 1px solid var(--border-color);
  }

  .profile-section:last-child {
    border-bottom: none;
  }

  .profile-section h3 {
    font-size: 16px;
    font-weight: 700;
    color: var(--text-primary);
    margin-bottom: 8px;
  }

  .section-desc {
    font-size: 14px;
    color: var(--text-secondary);
    margin-bottom: 16px;
  }

  /* Profile Header */
  .profile-header {
    display: flex;
    align-items: center;
    gap: 16px;
  }

  .profile-avatar {
    width: 72px;
    height: 72px;
    background: var(--btn-bg, #fff);
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 700;
    font-size: 28px;
    color: var(--btn-text, #000);
  }

  .profile-identity h2 {
    font-size: 20px;
    font-weight: 700;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .member-since {
    font-size: 13px;
    color: var(--text-secondary);
  }

  /* Starseed Select */
  .starseed-select-wrapper {
    margin-bottom: 12px;
  }

  .starseed-select {
    width: 100%;
    padding: 12px 16px;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    color: var(--text-primary);
    font-size: 14px;
    cursor: pointer;
    outline: none;
    appearance: none;
    background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' viewBox='0 0 24 24' fill='none' stroke='%23888' stroke-width='2'%3E%3Cpolyline points='6,9 12,15 18,9'/%3E%3C/svg%3E");
    background-repeat: no-repeat;
    background-position: right 16px center;
    padding-right: 40px;
  }

  .starseed-select:focus {
    border-color: var(--text-primary);
  }

  .starseed-select option {
    background: var(--bg-primary);
    color: var(--text-primary);
    padding: 8px;
  }

  .custom-starseed-input {
    display: flex;
    gap: 8px;
    margin-bottom: 12px;
  }

  .custom-starseed-input input {
    flex: 1;
    padding: 10px 14px;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    color: var(--text-primary);
    font-size: 14px;
    outline: none;
  }

  .custom-starseed-input input:focus {
    border-color: var(--text-primary);
  }

  .custom-save-btn {
    padding: 10px 20px;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    border: none;
    border-radius: 8px;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    transition: opacity 0.2s;
  }

  .custom-save-btn:hover {
    opacity: 0.9;
  }

  .selected-starseed {
    display: flex;
    align-items: center;
    gap: 8px;
    padding: 10px 14px;
    background: rgba(255, 255, 255, 0.05);
    border-radius: 8px;
    margin-bottom: 16px;
  }

  .selected-label {
    font-size: 13px;
    color: var(--text-secondary);
  }

  .selected-value {
    font-size: 14px;
    font-weight: 600;
    color: var(--text-primary);
  }

  /* Interests */
  .selected-interests {
    margin-bottom: 16px;
  }

  .interests-label {
    display: block;
    font-size: 13px;
    color: var(--text-secondary);
    margin-bottom: 10px;
  }

  .selected-interests-list {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
  }

  .available-interests {
    margin-bottom: 16px;
  }

  .interests-scroll-container {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
    max-height: 180px;
    overflow-y: auto;
    padding: 4px;
    margin: -4px;
  }

  .interests-scroll-container::-webkit-scrollbar {
    width: 6px;
  }

  .interests-scroll-container::-webkit-scrollbar-track {
    background: var(--bg-secondary);
    border-radius: 3px;
  }

  .interests-scroll-container::-webkit-scrollbar-thumb {
    background: var(--border-color);
    border-radius: 3px;
  }

  .interests-scroll-container::-webkit-scrollbar-thumb:hover {
    background: var(--text-secondary);
  }

  .interest-tag {
    padding: 8px 14px;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 20px;
    font-size: 13px;
    color: var(--text-secondary);
    cursor: pointer;
    transition: all 0.2s;
    display: flex;
    align-items: center;
    gap: 6px;
  }

  .interest-tag:hover {
    border-color: var(--text-secondary);
    color: var(--text-primary);
  }

  .interest-tag.selected {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    border-color: var(--btn-bg, #fff);
  }

  .interest-tag.selected:hover {
    opacity: 0.85;
  }

  .remove-x {
    font-size: 16px;
    font-weight: 400;
    line-height: 1;
    opacity: 0.7;
  }

  .interest-tag.selected:hover .remove-x {
    opacity: 1;
  }

  /* Toggle Option */
  .toggle-option {
    display: flex;
    align-items: center;
    gap: 10px;
    cursor: pointer;
    font-size: 14px;
    color: var(--text-secondary);
  }

  .toggle-option input[type="checkbox"] {
    width: 18px;
    height: 18px;
    accent-color: var(--accent-color);
    cursor: pointer;
  }

  /* Bio Textarea */
  textarea {
    width: 100%;
    padding: 14px;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    color: var(--text-primary);
    font-size: 14px;
    font-family: inherit;
    resize: vertical;
    outline: none;
    transition: border-color 0.2s;
  }

  textarea:focus {
    border-color: var(--text-primary);
  }

  textarea::placeholder {
    color: var(--text-secondary);
  }

  .char-count {
    display: block;
    text-align: right;
    font-size: 12px;
    color: var(--text-secondary);
    margin-top: 6px;
  }

  /* Theme Toggle */
  .theme-toggle-section {
    display: flex;
    align-items: center;
    justify-content: space-between;
  }

  .theme-toggle-section span {
    font-size: 14px;
    color: var(--text-secondary);
  }

  .theme-btn {
    padding: 8px 16px;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 6px;
    font-size: 14px;
    color: var(--text-primary);
    cursor: pointer;
    transition: background 0.2s;
  }

  .theme-btn:hover {
    background: var(--bg-hover);
  }

  /* Save Section */
  .save-section {
    margin-bottom: 32px;
  }

  .message {
    padding: 12px 16px;
    border-radius: 8px;
    font-size: 14px;
    margin-bottom: 16px;
  }

  .message.success {
    background: rgba(16, 185, 129, 0.1);
    color: #10b981;
    border: 1px solid rgba(16, 185, 129, 0.3);
  }

  .message.error {
    background: rgba(239, 68, 68, 0.1);
    color: #ef4444;
    border: 1px solid rgba(239, 68, 68, 0.3);
  }

  .save-btn {
    width: 100%;
    padding: 14px 24px;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    border: none;
    font-weight: 600;
    font-size: 14px;
    cursor: pointer;
    transition: opacity 0.2s;
  }

  .save-btn:hover:not(:disabled) {
    opacity: 0.9;
  }

  .save-btn:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  /* Danger Zone */
  .danger-zone {
    border-top: 1px solid var(--border-color);
    padding-top: 32px;
  }

  .logout-btn {
    padding: 10px 20px;
    background: transparent;
    border: 1px solid #ef4444;
    color: #ef4444;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    transition: all 0.2s;
  }

  .logout-btn:hover {
    background: rgba(239, 68, 68, 0.1);
  }

  /* Responsive */
  @media (max-width: 768px) {
    .profile-page {
      padding: 0 16px;
    }

    .page-header {
      padding: 20px 0;
    }

    .page-header h1 {
      font-size: 20px;
    }

    .profile-avatar {
      width: 60px;
      height: 60px;
      font-size: 24px;
    }

    .profile-identity h2 {
      font-size: 18px;
    }

    .starseed-select {
      padding: 10px 14px;
      font-size: 16px; /* Prevents iOS zoom */
    }

    .custom-starseed-input {
      flex-direction: column;
    }

    .custom-starseed-input input {
      font-size: 16px;
    }

    .interests-scroll-container {
      max-height: 150px;
    }

    .interest-tag {
      padding: 6px 12px;
      font-size: 12px;
    }
  }
</style>
