// Global stores for state management
import { writable, derived } from 'svelte/store';
import { supabase } from './supabase';

// Theme store - 'light' or 'dark'
function createThemeStore() {
  const { subscribe, set, update } = writable('dark');
  
  return {
    subscribe,
    toggle: () => update(t => t === 'dark' ? 'light' : 'dark'),
    set
  };
}

export const theme = createThemeStore();

// Font store - 'default' or 'monospace'
function createFontStore() {
  const { subscribe, set, update } = writable('default');
  
  // Load from localStorage on init (only in browser)
  if (typeof window !== 'undefined') {
    const saved = localStorage.getItem('font-preference');
    if (saved === 'monospace' || saved === 'default') {
      set(saved);
    } else {
      // Initialize with default if nothing saved
      localStorage.setItem('font-preference', 'default');
    }
  }
  
  return {
    subscribe,
    set: (font: string) => {
      set(font);
      if (typeof window !== 'undefined') {
        localStorage.setItem('font-preference', font);
      }
    },
    toggle: () => update(f => {
      const newFont = f === 'default' ? 'monospace' : 'default';
      if (typeof window !== 'undefined') {
        localStorage.setItem('font-preference', newFont);
      }
      return newFont;
    })
  };
}

export const font = createFontStore();

// Messages modal store
export const messagesOpen = writable(false);
export const activeConversation = writable(null);
export const conversations = writable([]);
export const messages = writable([]);

// Notifications store
export const notificationsOpen = writable(false);
export const notifications = writable<any[]>([]);
export const unreadCount = writable(0);

// Notification store with actions
function createNotificationStore() {
  const { subscribe, set, update } = writable<any[]>([]);

  return {
    subscribe,
    set,
    update,
    
    // Load notifications for a user
    async load(userId: string) {
      const { data, error } = await supabase.rpc('get_user_notifications', { uid: userId });
      if (!error && data) {
        set(data);
        // Update unread count
        const unread = data.filter((n: any) => !n.is_read).length;
        unreadCount.set(unread);
      }
    },

    // Load unread count only
    async loadCount(userId: string) {
      const { data, error } = await supabase.rpc('get_unread_notification_count', { uid: userId });
      if (!error && data !== null) {
        unreadCount.set(data);
      }
    },

    // Mark single notification as read
    async markRead(notificationId: string) {
      await supabase.rpc('mark_notification_read', { notification_id: notificationId });
      update(notifs => notifs.map(n => 
        n.id === notificationId ? { ...n, is_read: true } : n
      ));
      unreadCount.update(c => Math.max(0, c - 1));
    },

    // Mark all as read
    async markAllRead(userId: string) {
      await supabase.rpc('mark_all_notifications_read', { uid: userId });
      update(notifs => notifs.map(n => ({ ...n, is_read: true })));
      unreadCount.set(0);
    },

    // Add new notification (for realtime)
    add(notification: any) {
      update(notifs => [notification, ...notifs]);
      if (!notification.is_read) {
        unreadCount.update(c => c + 1);
      }
    },

    // Clear all
    clear() {
      set([]);
      unreadCount.set(0);
    }
  };
}

export const notificationStore = createNotificationStore();

// Re-export auth stores for convenience
export { 
  auth, 
  isAuthenticated, 
  isModerator, 
  currentUser, 
  canPost, 
  remainingPosts, 
  POST_LIMIT,
  MAX_CONTENT_LENGTH,
  isValidEmail,
  validatePassword,
  validateUsername
} from './auth';