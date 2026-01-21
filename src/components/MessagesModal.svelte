<script>
  import { supabase } from '$lib/supabase';
  import { activeConversation, conversations, messages, currentUser, isAuthenticated } from '$lib/stores';
  import { onMount, onDestroy } from 'svelte';
  import { getAnonHash } from '$lib/anon';
  import { createEventDispatcher } from 'svelte';
  import { goto } from '$app/navigation';

  // Inline mode shows messages list in sidebar
  export let inline = false;

  const dispatch = createEventDispatcher();

  let messageText = '';
  let channel = null;
  let messagesContainer;
  let hoveredConv = null;
  let usernames = {}; // Cache for anon_hash -> username mappings
  let menuOpen = null; // Track which conversation's menu is open
  let blocking = false;

  // Load conversations and fetch usernames
  const loadConversations = async () => {
    const { data } = await supabase
      .from('conversations')
      .select('*')
      .or(`participant_1.eq.${getAnonHash()},participant_2.eq.${getAnonHash()}`)
      .order('updated_at', { ascending: false });
    conversations.set(data || []);
    
    // Fetch usernames for all participants
    if (data && data.length > 0) {
      const hashes = new Set();
      data.forEach(conv => {
        hashes.add(conv.participant_1);
        hashes.add(conv.participant_2);
      });
      await fetchUsernames([...hashes]);
    }
  };
  
  // Fetch usernames for given anon_hashes
  const fetchUsernames = async (hashes) => {
    const { data, error } = await supabase
      .from('users')
      .select('anon_hash, username')
      .in('anon_hash', hashes);
    
    if (!error && data) {
      data.forEach(user => {
        usernames[user.anon_hash] = user.username;
      });
      usernames = usernames; // Trigger reactivity
    }
  };
  
  // Get display name for a participant
  const getDisplayName = (hash) => {
    if (usernames[hash]) {
      return '@' + usernames[hash];
    }
    return 'Anon-' + hash.slice(0, 6);
  };

  // Load messages for active conversation
  const loadMessages = async (conversationId) => {
    const { data } = await supabase
      .from('messages')
      .select('*')
      .eq('conversation_id', conversationId)
      .order('created_at', { ascending: true });
    messages.set(data || []);
    scrollToBottom();
  };

  // Subscribe to realtime messages
  const subscribeToMessages = (conversationId) => {
    if (channel) channel.unsubscribe();
    
    channel = supabase
      .channel(`messages:${conversationId}`)
      .on('postgres_changes', {
        event: 'INSERT',
        schema: 'public',
        table: 'messages',
        filter: `conversation_id=eq.${conversationId}`
      }, (payload) => {
        messages.update(m => [...m, payload.new]);
        scrollToBottom();
      })
      .subscribe();
  };

  // Send message
  const sendMessage = async () => {
    if (!messageText.trim() || !$activeConversation) return;
    
    await supabase.from('messages').insert({
      conversation_id: $activeConversation.id,
      sender_hash: getAnonHash(),
      content: messageText
    });
    
    // Update conversation timestamp and last message
    await supabase
      .from('conversations')
      .update({ 
        updated_at: new Date().toISOString(),
        last_message: messageText.slice(0, 100)
      })
      .eq('id', $activeConversation.id);
    
    messageText = '';
    loadConversations(); // Refresh to show updated last message
  };

  // Open conversation in center column
  const openConversation = (conv) => {
    activeConversation.set(conv);
    loadMessages(conv.id);
    subscribeToMessages(conv.id);
  };

  // Delete conversation
  const deleteConversation = async (conv, event) => {
    event.stopPropagation();
    
    // Delete all messages first
    await supabase
      .from('messages')
      .delete()
      .eq('conversation_id', conv.id);
    
    // Delete conversation
    await supabase
      .from('conversations')
      .delete()
      .eq('id', conv.id);
    
    // Clear if it was active
    if ($activeConversation?.id === conv.id) {
      activeConversation.set(null);
      messages.set([]);
    }
    
    loadConversations();
  };

  // Close active conversation
  const closeConversation = () => {
    activeConversation.set(null);
    messages.set([]);
    if (channel) channel.unsubscribe();
  };

  const scrollToBottom = () => {
    setTimeout(() => {
      if (messagesContainer) {
        messagesContainer.scrollTop = messagesContainer.scrollHeight;
      }
    }, 50);
  };

  const formatTime = (timestamp) => {
    if (!timestamp) return '';
    const date = new Date(timestamp);
    const now = new Date();
    const diff = now - date;
    
    // Less than 24 hours - show time
    if (diff < 86400000) {
      return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    }
    // Less than 7 days - show day
    if (diff < 604800000) {
      return date.toLocaleDateString([], { weekday: 'short' });
    }
    // Otherwise show date
    return date.toLocaleDateString([], { month: 'short', day: 'numeric' });
  };

  const getOtherParticipant = (conv) => {
    const myHash = getAnonHash();
    return conv.participant_1 === myHash ? conv.participant_2 : conv.participant_1;
  };
  
  // Toggle dropdown menu
  const toggleMenu = (convId, event) => {
    event.stopPropagation();
    menuOpen = menuOpen === convId ? null : convId;
  };
  
  // Close dropdown menu
  const closeMenu = () => {
    menuOpen = null;
  };
  
  // Open profile of the other participant
  const openProfile = (conv, event) => {
    event.stopPropagation();
    const otherHash = getOtherParticipant(conv);
    const username = usernames[otherHash];
    if (username) {
      goto(`/u/${username}`);
    }
    closeMenu();
  };
  
  // Block user
  const blockUser = async (conv, event) => {
    event.stopPropagation();
    if (!$isAuthenticated || !$currentUser || blocking) return;
    
    const confirmed = confirm('Are you sure you want to block this user? You will no longer receive messages from them.');
    if (!confirmed) {
      closeMenu();
      return;
    }
    
    blocking = true;
    
    try {
      const blockedHash = getOtherParticipant(conv);
      
      // Insert into blocks table
      const { error } = await supabase
        .from('blocks')
        .insert({
          blocker_id: $currentUser.id,
          blocked_hash: blockedHash
        });
      
      if (error) throw error;
      
      alert('User blocked successfully. You will no longer receive messages from them.');
      
      // Delete the conversation after blocking
      await deleteConversation(conv, event);
    } catch (err) {
      console.error('Failed to block user:', err);
      alert('Failed to block user. Please try again.');
    } finally {
      blocking = false;
      closeMenu();
    }
  };

  onMount(() => {
    loadConversations();
    // Close menu when clicking outside
    const handleClickOutside = () => closeMenu();
    document.addEventListener('click', handleClickOutside);
    return () => document.removeEventListener('click', handleClickOutside);
  });

  onDestroy(() => {
    if (channel) channel.unsubscribe();
  });
</script>

{#if inline}
  <!-- Sidebar Conversation List -->
  <div class="messages-list-sidebar">
    {#each $conversations as conv}
      {@const otherHash = getOtherParticipant(conv)}
      {@const displayName = getDisplayName(otherHash)}
      {@const avatarLetter = usernames[otherHash] ? usernames[otherHash].charAt(0).toUpperCase() : otherHash.charAt(0).toUpperCase()}
      <button 
        class="conv-box"
        class:active={$activeConversation?.id === conv.id}
        on:click={() => openConversation(conv)}
        on:mouseenter={() => hoveredConv = conv.id}
        on:mouseleave={() => { hoveredConv = null; if (menuOpen !== conv.id) closeMenu(); }}
      >
        <div class="conv-avatar">{avatarLetter}</div>
        <div class="conv-details">
          <div class="conv-top">
            <span class="conv-name">{displayName}</span>
            <span class="conv-time">{formatTime(conv.updated_at)}</span>
          </div>
          <span class="conv-preview">{conv.last_message || 'No messages yet'}</span>
        </div>
        {#if hoveredConv === conv.id || menuOpen === conv.id}
          <div class="conv-actions">
            <button 
              class="menu-btn" 
              on:click={(e) => toggleMenu(conv.id, e)}
              title="More options"
            >
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                <polyline points="6,9 12,15 18,9"></polyline>
              </svg>
            </button>
            {#if menuOpen === conv.id}
              <div class="dropdown-menu">
                <button class="dropdown-item" on:click={(e) => { e.stopPropagation(); closeConversation(); closeMenu(); }}>
                  <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                    <line x1="18" y1="6" x2="6" y2="18"></line>
                    <line x1="6" y1="6" x2="18" y2="18"></line>
                  </svg>
                  Close
                </button>
                {#if usernames[otherHash]}
                  <button class="dropdown-item" on:click={(e) => openProfile(conv, e)}>
                    <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                      <path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"></path>
                      <polyline points="15 3 21 3 21 9"></polyline>
                      <line x1="10" y1="14" x2="21" y2="3"></line>
                    </svg>
                    Open Profile
                  </button>
                {/if}
                <button class="dropdown-item danger" on:click={(e) => blockUser(conv, e)} disabled={blocking}>
                  <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                    <circle cx="12" cy="12" r="10"></circle>
                    <line x1="4.93" y1="4.93" x2="19.07" y2="19.07"></line>
                  </svg>
                  {blocking ? 'Blocking...' : 'Block'}
                </button>
              </div>
            {/if}
          </div>
        {/if}
      </button>
    {:else}
      <div class="no-conversations">
        <p>No messages yet</p>
      </div>
    {/each}
  </div>
{/if}

<style>
  /* Sidebar Messages List */
  .messages-list-sidebar {
    display: flex;
    flex-direction: column;
    gap: 0;
  }

  .conv-box {
    position: relative;
    width: 100%;
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 12px;
    border: none;
    background: none;
    cursor: pointer;
    text-align: left;
    transition: background 0.2s;
    border-bottom: 1px solid var(--border-color);
  }

  .conv-box:last-child {
    border-bottom: none;
  }

  .conv-box:hover {
    background: var(--bg-hover);
  }

  .conv-box.active {
    background: var(--bg-secondary);
    border-left: 2px solid var(--accent-color);
  }

  .conv-avatar {
    width: 36px;
    height: 36px;
    background: var(--btn-bg, #fff);
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 600;
    font-size: 14px;
    color: var(--btn-text, #000);
    flex-shrink: 0;
  }

  .conv-details {
    flex: 1;
    min-width: 0;
    display: flex;
    flex-direction: column;
    gap: 2px;
  }

  .conv-top {
    display: flex;
    justify-content: space-between;
    align-items: center;
  }

  .conv-name {
    font-weight: 600;
    color: var(--text-primary);
    font-size: 13px;
  }

  .conv-time {
    font-size: 11px;
    color: var(--text-secondary);
  }

  .conv-preview {
    font-size: 12px;
    color: var(--text-secondary);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .conv-actions {
    position: absolute;
    right: 8px;
    top: 50%;
    transform: translateY(-50%);
    display: flex;
    align-items: center;
    gap: 4px;
  }

  .menu-btn {
    width: 28px;
    height: 28px;
    background: var(--bg-secondary);
    border: 1px solid var(--border-color);
    border-radius: 6px;
    color: var(--text-secondary);
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: background 0.2s, color 0.2s;
  }

  .menu-btn:hover {
    background: var(--bg-hover);
    color: var(--text-primary);
  }

  .dropdown-menu {
    position: absolute;
    top: 100%;
    right: 0;
    margin-top: 4px;
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
    min-width: 140px;
    z-index: 100;
    overflow: hidden;
  }

  .dropdown-item {
    display: flex;
    align-items: center;
    gap: 8px;
    width: 100%;
    padding: 10px 14px;
    background: none;
    border: none;
    font-size: 13px;
    color: var(--text-primary);
    cursor: pointer;
    transition: background 0.2s;
    text-align: left;
  }

  .dropdown-item:hover {
    background: var(--bg-hover);
  }

  .dropdown-item.danger {
    color: #ef4444;
  }

  .dropdown-item.danger:hover {
    background: rgba(239, 68, 68, 0.1);
  }

  .dropdown-item:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .no-conversations {
    padding: 24px 12px;
    text-align: center;
    color: var(--text-secondary);
    font-size: 13px;
  }
</style>
