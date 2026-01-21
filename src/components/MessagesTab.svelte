<script>
  import { supabase } from '$lib/supabase';
  import { getAnonHash } from '$lib/anon';
  import { onDestroy } from 'svelte';

  // Props
  export let filter = 'all'; // 'all', 'unread'

  // State - using local state instead of global stores to avoid conflict with ChatView
  let conversations = [];
  let loading = false;
  let loadingMessages = false;
  let messageText = '';
  let messagesContainer;
  let channel = null;
  let currentConversation = null; // Local state for active conversation
  let chatMessages = []; // Local state for messages
  let usernames = {}; // Cache for anon_hash -> username mappings

  // Load conversations
  export const loadConversations = async () => {
    loading = true;
    const myHash = getAnonHash();
    
    const { data, error } = await supabase
      .from('conversations')
      .select('*')
      .or(`participant_1.eq.${myHash},participant_2.eq.${myHash}`)
      .order('updated_at', { ascending: false });
    
    if (!error && data) {
      conversations = data;
      
      // Fetch usernames for all participants
      const hashes = new Set();
      data.forEach(conv => {
        hashes.add(conv.participant_1);
        hashes.add(conv.participant_2);
      });
      await fetchUsernames([...hashes]);
    }
    loading = false;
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
    // Clean up previous subscription
    if (channel) {
      await supabase.removeChannel(channel);
      channel = null;
    }
    
    loadingMessages = true;
    const { data, error } = await supabase
      .from('messages')
      .select('*')
      .eq('conversation_id', conversationId)
      .order('created_at', { ascending: true });
    
    if (!error && data) {
      chatMessages = data;
    } else {
      chatMessages = [];
    }
    loadingMessages = false;
    scrollToBottom();
    
    // Subscribe to new messages
    channel = supabase
      .channel(`messages-tab-${conversationId}`)
      .on('postgres_changes', {
        event: 'INSERT',
        schema: 'public',
        table: 'messages',
        filter: `conversation_id=eq.${conversationId}`
      }, (payload) => {
        // Check if message already exists to avoid duplicates
        const exists = chatMessages.some(msg => msg.id === payload.new.id);
        if (!exists) {
          chatMessages = [...chatMessages, payload.new];
        }
        scrollToBottom();
      })
      .subscribe();
  };

  // Cleanup on destroy
  onDestroy(() => {
    if (channel) {
      supabase.removeChannel(channel);
    }
  });

  // Send message
  const sendMessage = async () => {
    if (!messageText.trim() || !currentConversation) return;
    
    const { data, error } = await supabase.from('messages').insert({
      conversation_id: currentConversation.id,
      sender_hash: getAnonHash(),
      content: messageText
    }).select().single();
    
    // Add message to local state immediately for responsiveness
    if (!error && data) {
      const exists = chatMessages.some(msg => msg.id === data.id);
      if (!exists) {
        chatMessages = [...chatMessages, data];
      }
    }
    
    // Update conversation timestamp and last message
    await supabase
      .from('conversations')
      .update({ 
        updated_at: new Date().toISOString(),
        last_message: messageText.slice(0, 100)
      })
      .eq('id', currentConversation.id);
    
    messageText = '';
    scrollToBottom();
  };

  // Open a conversation
  const openConversation = (conv) => {
    currentConversation = conv;
    loadMessages(conv.id);
  };

  // Close chat and go back to list
  export const closeChat = async () => {
    if (channel) {
      await supabase.removeChannel(channel);
      channel = null;
    }
    currentConversation = null;
    chatMessages = [];
  };

  // Delete conversation
  const deleteConversation = async (convId, e) => {
    e.stopPropagation();
    
    // Delete messages first, then conversation
    await supabase.from('messages').delete().eq('conversation_id', convId);
    await supabase.from('conversations').delete().eq('id', convId);
    
    conversations = conversations.filter(c => c.id !== convId);
    
    if (currentConversation?.id === convId) {
      closeChat();
    }
  };

  const scrollToBottom = () => {
    setTimeout(() => {
      if (messagesContainer) {
        messagesContainer.scrollTop = messagesContainer.scrollHeight;
      }
    }, 50);
  };

  // Scroll to bottom when messages change
  $: if (chatMessages.length > 0) {
    scrollToBottom();
  }

  const formatMsgTime = (timestamp) => {
    if (!timestamp) return '';
    const date = new Date(timestamp);
    return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
  };

  const formatConvTime = (timestamp) => {
    if (!timestamp) return '';
    const date = new Date(timestamp);
    const now = new Date();
    const diffDays = Math.floor((now - date) / (1000 * 60 * 60 * 24));
    
    if (diffDays === 0) {
      return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    } else if (diffDays === 1) {
      return 'Yesterday';
    } else if (diffDays < 7) {
      return date.toLocaleDateString([], { weekday: 'short' });
    } else {
      return date.toLocaleDateString([], { month: 'short', day: 'numeric' });
    }
  };

  const getOtherParticipant = (conv) => {
    const myHash = getAnonHash();
    return conv.participant_1 === myHash ? conv.participant_2 : conv.participant_1;
  };

</script>

{#if currentConversation}
  <!-- Active Chat View -->
  <div class="chat-view">
    <div class="chat-header">
      {@const otherHash = getOtherParticipant(currentConversation)}
      {@const displayName = getDisplayName(otherHash)}
      {@const avatarLetter = usernames[otherHash] ? usernames[otherHash].charAt(0).toUpperCase() : otherHash.charAt(0).toUpperCase()}
      <button class="back-to-list-btn" on:click={closeChat}>
        <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <polyline points="15,18 9,12 15,6"></polyline>
        </svg>
      </button>
      <div class="chat-user">
        <div class="chat-avatar">{avatarLetter}</div>
        <span class="chat-name">{displayName}</span>
      </div>
    </div>

    <div class="chat-messages" bind:this={messagesContainer}>
      {#if loadingMessages}
        <div class="no-messages">
          <p>Loading messages...</p>
        </div>
      {:else}
        {#each chatMessages as msg}
          <div class="chat-msg" class:own={msg.sender_hash === getAnonHash()}>
            <div class="msg-bubble">
              <p>{msg.content}</p>
              <span class="msg-time">{formatMsgTime(msg.created_at)}</span>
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
{:else}
  <!-- Conversations List -->
  <div class="messages-list">
    {#if loading}
      <div class="loading-state">
        <p>Loading messages...</p>
      </div>
    {:else if conversations.length === 0}
      <div class="empty-messages">
        <p>No conversations yet</p>
        <span>Start a conversation from someone's profile</span>
      </div>
    {:else}
      {#each conversations as conv}
        {@const otherHash = getOtherParticipant(conv)}
        {@const displayName = getDisplayName(otherHash)}
        {@const avatarLetter = usernames[otherHash] ? usernames[otherHash].charAt(0).toUpperCase() : otherHash.charAt(0).toUpperCase()}
        <div class="conv-row" on:click={() => openConversation(conv)}>
          <div class="conv-avatar">{avatarLetter}</div>
          <span class="conv-name">{displayName}</span>
          <span class="conv-preview">{conv.last_message || 'No messages yet'}</span>
          <span class="conv-time">{formatConvTime(conv.updated_at)}</span>
          <button class="delete-conv-btn" on:click={(e) => deleteConversation(conv.id, e)} title="Delete">
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <polyline points="3,6 5,6 21,6"></polyline>
              <path d="M19,6v14a2,2,0,0,1-2,2H7a2,2,0,0,1-2-2V6m3,0V4a2,2,0,0,1,2-2h4a2,2,0,0,1,2,2V6"></path>
            </svg>
          </button>
        </div>
      {/each}
    {/if}
  </div>
{/if}

<style>
  /* Messages List */
  .messages-list {
    display: flex;
    flex-direction: column;
  }

  .loading-state {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  .empty-messages {
    padding: 48px 20px;
    text-align: center;
    color: var(--text-secondary);
  }

  .empty-messages p {
    font-size: 18px;
    font-weight: 600;
    color: var(--text-primary);
    margin-bottom: 4px;
  }

  .empty-messages span {
    font-size: 14px;
  }

  /* Conversation Row */
  .conv-row {
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 14px 20px;
    border-bottom: 1px solid var(--border-color);
    cursor: pointer;
    transition: background 0.2s;
  }

  .conv-row:hover {
    background: var(--bg-hover);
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

  .conv-name {
    font-weight: 600;
    font-size: 14px;
    color: var(--text-primary);
    white-space: nowrap;
    flex-shrink: 0;
  }

  .conv-preview {
    flex: 1;
    font-size: 14px;
    color: var(--text-secondary);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
    min-width: 0;
  }

  .conv-time {
    font-size: 12px;
    color: var(--text-secondary);
    white-space: nowrap;
    flex-shrink: 0;
  }

  .delete-conv-btn {
    background: transparent;
    border: none;
    padding: 6px;
    color: var(--text-secondary);
    cursor: pointer;
    opacity: 0;
    transition: opacity 0.2s, color 0.2s;
    flex-shrink: 0;
  }

  .conv-row:hover .delete-conv-btn {
    opacity: 1;
  }

  .delete-conv-btn:hover {
    color: #ef4444;
  }

  /* Chat View */
  .chat-view {
    display: flex;
    flex-direction: column;
    height: calc(100vh - 130px);
    min-height: 400px;
    background: var(--bg-primary);
  }

  .chat-header {
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 16px 20px;
    border-bottom: 1px solid var(--border-color);
    background: var(--bg-primary);
  }

  .back-to-list-btn {
    background: none;
    border: none;
    padding: 4px;
    color: var(--text-secondary);
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: color 0.2s;
  }

  .back-to-list-btn:hover {
    color: var(--text-primary);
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

  .chat-messages {
    flex: 1;
    overflow-y: auto;
    padding: 20px;
    display: flex;
    flex-direction: column;
    gap: 12px;
  }

  .chat-msg {
    display: flex;
  }

  .chat-msg.own {
    justify-content: flex-end;
  }

  .msg-bubble {
    max-width: 70%;
    padding: 12px 16px;
    border-radius: 18px;
    background: var(--bg-secondary);
  }

  .chat-msg.own .msg-bubble {
    background: var(--btn-bg, #fff);
    color: var(--btn-text, #000);
  }

  .msg-bubble p {
    margin: 0;
    font-size: 14px;
    line-height: 1.5;
    word-wrap: break-word;
  }

  .msg-time {
    font-size: 11px;
    opacity: 0.7;
    display: block;
    margin-top: 4px;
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
    .conv-row {
      padding: 12px 16px;
      gap: 10px;
    }

    .conv-avatar {
      width: 32px;
      height: 32px;
      font-size: 12px;
    }

    .conv-name {
      font-size: 13px;
    }

    .conv-preview {
      font-size: 13px;
    }

    .conv-time {
      font-size: 11px;
    }

    .chat-view {
      height: calc(100vh - 120px);
    }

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
      padding: 16px;
      gap: 10px;
    }

    .msg-bubble {
      max-width: 85%;
      padding: 10px 14px;
      border-radius: 16px;
    }

    .chat-input {
      padding: 12px 16px;
      gap: 10px;
    }

    .chat-input input {
      padding: 10px 14px;
      font-size: 16px;
    }

    .chat-input button {
      width: 40px;
      height: 40px;
    }
  }

  @media (max-width: 480px) {
    .conv-row {
      padding: 10px 12px;
      gap: 8px;
    }

    .conv-avatar {
      width: 28px;
      height: 28px;
      font-size: 11px;
    }

    .conv-name {
      font-size: 12px;
    }

    .conv-preview {
      font-size: 12px;
    }

    .conv-time {
      display: none;
    }

    .chat-header {
      padding: 10px 12px;
    }

    .chat-messages {
      padding: 12px;
    }

    .chat-input {
      padding: 10px 12px;
    }
  }
</style>
