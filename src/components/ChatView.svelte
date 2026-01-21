<script>
  import { supabase } from '$lib/supabase';
  import { activeConversation, messages, currentUser, isAuthenticated } from '$lib/stores';
  import { onDestroy } from 'svelte';
  import { getAnonHash } from '$lib/anon';

  let messageText = '';
  let messagesContainer;
  let channel = null;
  let showBlockMenu = false;
  let blocking = false;
  let loadingMessages = false;

  // Subscribe to realtime messages and load existing when conversation changes
  $: if ($activeConversation?.id) {
    loadAndSubscribe($activeConversation.id);
  }

  const loadAndSubscribe = async (conversationId) => {
    // Clean up previous subscription
    if (channel) {
      await supabase.removeChannel(channel);
      channel = null;
    }
    
    // Load existing messages
    loadingMessages = true;
    const { data, error } = await supabase
      .from('messages')
      .select('*')
      .eq('conversation_id', conversationId)
      .order('created_at', { ascending: true });
    
    if (!error && data) {
      messages.set(data);
    } else {
      messages.set([]);
    }
    loadingMessages = false;
    scrollToBottom();
    
    // Subscribe to new messages
    channel = supabase
      .channel(`chat-messages-${conversationId}`)
      .on('postgres_changes', {
        event: 'INSERT',
        schema: 'public',
        table: 'messages',
        filter: `conversation_id=eq.${conversationId}`
      }, (payload) => {
        // Check if message already exists to avoid duplicates
        messages.update(m => {
          const exists = m.some(msg => msg.id === payload.new.id);
          if (exists) return m;
          return [...m, payload.new];
        });
        scrollToBottom();
      })
      .subscribe((status) => {
        console.log('Realtime subscription status:', status);
      });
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
  };

  // Close chat
  const closeChat = async () => {
    if (channel) {
      await supabase.removeChannel(channel);
      channel = null;
    }
    activeConversation.set(null);
    messages.set([]);
  };

  const scrollToBottom = () => {
    setTimeout(() => {
      if (messagesContainer) {
        messagesContainer.scrollTop = messagesContainer.scrollHeight;
      }
    }, 50);
  };

  // Scroll to bottom when messages change
  $: if ($messages.length > 0) {
    scrollToBottom();
  }

  const formatTime = (timestamp) => {
    if (!timestamp) return '';
    const date = new Date(timestamp);
    return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
  };

  const getOtherParticipant = (conv) => {
    if (!conv) return '';
    // If recipientHash is already set, use it
    if (conv.recipientHash) return conv.recipientHash;
    // Otherwise calculate from participants
    const myHash = getAnonHash();
    if (conv.participant_1 === myHash) return conv.participant_2 || '';
    return conv.participant_1 || '';
  };

  const toggleBlockMenu = () => {
    showBlockMenu = !showBlockMenu;
  };

  const blockUser = async () => {
    if (!$isAuthenticated || !$currentUser || blocking) return;
    
    const confirmed = confirm('Are you sure you want to block this user? You will no longer receive messages from them.');
    if (!confirmed) return;
    
    blocking = true;
    
    try {
      const blockedHash = getOtherParticipant($activeConversation);
      
      // Insert into blocks table
      const { error } = await supabase
        .from('blocks')
        .insert({
          blocker_id: $currentUser.id,
          blocked_hash: blockedHash
        });
      
      if (error) throw error;
      
      alert('User blocked successfully. You will no longer receive messages from them.');
      closeChat();
    } catch (err) {
      console.error('Failed to block user:', err);
      alert('Failed to block user. Please try again.');
    } finally {
      blocking = false;
      showBlockMenu = false;
    }
  };

  onDestroy(() => {
    if (channel) {
      supabase.removeChannel(channel);
    }
  });
</script>

{#if $activeConversation}
  {@const otherParticipant = getOtherParticipant($activeConversation)}
  <div class="chat-view">
    <div class="chat-header">
      <div class="chat-user">
        <div class="chat-avatar">{(otherParticipant || '?').charAt(0).toUpperCase()}</div>
        <div class="chat-user-info">
          <span class="chat-name">
            {#if $activeConversation.recipientUsername}
              @{$activeConversation.recipientUsername}
            {:else if otherParticipant}
              Anon-{otherParticipant.slice(0, 6)}
            {:else}
              Unknown
            {/if}
          </span>
        </div>
      </div>
      <div class="chat-header-actions">
        <div class="menu-wrapper">
          <button class="menu-btn" on:click={toggleBlockMenu} title="More options">
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <circle cx="12" cy="12" r="1"></circle>
              <circle cx="12" cy="5" r="1"></circle>
              <circle cx="12" cy="19" r="1"></circle>
            </svg>
          </button>
          {#if showBlockMenu}
            <div class="dropdown-menu">
              <button class="dropdown-item danger" on:click={blockUser} disabled={blocking}>
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                  <circle cx="12" cy="12" r="10"></circle>
                  <line x1="4.93" y1="4.93" x2="19.07" y2="19.07"></line>
                </svg>
                {blocking ? 'Blocking...' : 'Block User'}
              </button>
            </div>
          {/if}
        </div>
        <button class="close-chat-btn" on:click={closeChat}>×</button>
      </div>
    </div>

    <div class="chat-messages" bind:this={messagesContainer}>
      {#if loadingMessages}
        <div class="loading-messages">
          <p>Loading messages...</p>
        </div>
      {:else}
        {#each $messages as msg}
          <div class="chat-msg" class:own={msg.sender_hash === getAnonHash()}>
            <div class="msg-bubble">
              <p>{msg.content}</p>
              <span class="msg-time">{formatTime(msg.created_at)}</span>
            </div>
          </div>
        {:else}
          <div class="no-messages">
            <p>No messages yet</p>
            <span>Send a message to start the conversation</span>
          </div>
        {/each}
      {/if}
    </div>

    <div class="chat-input">
      <input 
        type="text" 
        bind:value={messageText}
        placeholder="Type a message..."
        on:keydown={(e) => e.key === 'Enter' && sendMessage()}
      />
      <button on:click={sendMessage} disabled={!messageText.trim()}>
        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <line x1="22" y1="2" x2="11" y2="13"></line>
          <polygon points="22 2 15 22 11 13 2 9 22 2"></polygon>
        </svg>
      </button>
    </div>
  </div>
{/if}

<style>
  .chat-view {
    display: flex;
    flex-direction: column;
    height: 100%;
    min-height: 400px;
    background: var(--bg-primary);
  }

  .chat-header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
    background: var(--bg-primary);
  }

  .chat-user {
    display: flex;
    align-items: center;
    gap: 12px;
  }

  .chat-avatar {
    width: 40px;
    height: 40px;
    background: var(--btn-bg, #fff);
    border-radius: 50%;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 600;
    font-size: 16px;
    color: var(--btn-text, #000);
  }

  .chat-name {
    font-weight: 600;
    font-size: 16px;
    color: var(--text-primary);
  }

  .chat-user-info {
    display: flex;
    flex-direction: column;
  }

  .chat-header-actions {
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .menu-wrapper {
    position: relative;
  }

  .menu-btn {
    background: none;
    border: none;
    padding: 8px;
    cursor: pointer;
    color: var(--text-secondary);
    border-radius: 50%;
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
    background: var(--bg-primary);
    border: 1px solid var(--border-color);
    border-radius: 8px;
    box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
    min-width: 150px;
    z-index: 100;
    overflow: hidden;
  }

  .dropdown-item {
    display: flex;
    align-items: center;
    gap: 8px;
    width: 100%;
    padding: 12px 16px;
    background: none;
    border: none;
    font-size: 14px;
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

  .close-chat-btn {
    background: none;
    border: none;
    font-size: 24px;
    color: var(--text-secondary);
    cursor: pointer;
    padding: 4px 8px;
    line-height: 1;
  }

  .close-chat-btn:hover {
    color: var(--text-primary);
  }

  .chat-messages {
    flex: 1;
    overflow-y: auto;
    padding: 16px 12px;
    display: flex;
    flex-direction: column;
    gap: 4px;
    background: var(--bg-primary);
  }

  .chat-msg {
    display: flex;
    padding: 2px 0;
  }

  .chat-msg.own {
    justify-content: flex-end;
  }

  .msg-bubble {
    max-width: 85%;
    min-width: 80px;
    padding: 8px 12px;
    border-radius: 8px;
    background: var(--bg-secondary);
    position: relative;
  }

  .chat-msg.own .msg-bubble {
    background: #075e54;
    color: #fff;
    border-radius: 8px 0 8px 8px;
  }

  .chat-msg:not(.own) .msg-bubble {
    border-radius: 0 8px 8px 8px;
  }

  .msg-bubble p {
    margin: 0;
    font-size: 15px;
    line-height: 1.4;
    word-wrap: break-word;
  }

  .msg-time {
    font-size: 11px;
    opacity: 0.6;
    display: block;
    text-align: right;
    margin-top: 2px;
    margin-bottom: -2px;
  }

  .chat-msg.own .msg-time {
    color: rgba(255, 255, 255, 0.7);
  }

  .loading-messages {
    flex: 1;
    display: flex;
    align-items: center;
    justify-content: center;
    color: var(--text-secondary);
  }

  .loading-messages p {
    font-size: 14px;
  }

  .no-messages {
    flex: 1;
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    color: var(--text-secondary);
    text-align: center;
  }

  .no-messages p {
    font-size: 16px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .no-messages span {
    font-size: 14px;
  }

  .chat-input {
    display: flex;
    gap: 12px;
    padding: 16px 20px;
    border-top: 1px solid var(--border-color);
    background: var(--bg-primary);
  }

  .chat-input input {
    flex: 1;
    padding: 12px 16px;
    border: 1px solid var(--border-color);
    border-radius: 24px;
    background: var(--bg-secondary);
    color: var(--text-primary);
    font-size: 14px;
    outline: none;
    transition: border-color 0.2s;
  }

  .chat-input input:focus {
    border-color: var(--text-primary);
  }

  .chat-input button {
    width: 44px;
    height: 44px;
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
    border: none;
    border-radius: 50%;
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: opacity 0.2s;
  }

  .chat-input button:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }

  .chat-input button:hover:not(:disabled) {
    opacity: 0.9;
  }

  /* Responsive */
  @media (max-width: 768px) {
    .chat-header {
      padding: 12px 16px;
    }

    .chat-avatar {
      width: 36px;
      height: 36px;
      font-size: 14px;
    }

    .chat-name {
      font-size: 14px;
    }

    .chat-messages {
      padding: 12px 8px;
      gap: 3px;
    }

    .msg-bubble {
      max-width: 90%;
      padding: 8px 12px;
    }

    .msg-bubble p {
      font-size: 15px;
    }

    .chat-input {
      padding: 12px 16px;
      gap: 10px;
    }

    .chat-input input {
      padding: 10px 14px;
      font-size: 16px; /* Prevents iOS zoom */
    }

    .chat-input button {
      width: 40px;
      height: 40px;
    }
  }
</style>
