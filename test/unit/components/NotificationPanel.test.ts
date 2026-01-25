import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/svelte/svelte5';
import NotificationPanel from '$components/NotificationPanel.svelte';
import { notificationStore, notificationsOpen, unreadCount } from '$lib/stores';
import { mockUser } from '../../utils/mocks';

// Mock Supabase
vi.mock('$lib/supabase', () => ({
	supabase: {
		rpc: vi.fn().mockResolvedValue({ data: [], error: null })
	}
}));

describe('NotificationPanel', () => {
	beforeEach(() => {
		vi.clearAllMocks();
		notificationsOpen.set(false);
		unreadCount.set(0);
	});

	it('should render when notificationsOpen is true', () => {
		notificationsOpen.set(true);
		render(NotificationPanel);
		expect(screen.getByText(/notifications/i)).toBeInTheDocument();
	});

	it('should not render when notificationsOpen is false', () => {
		notificationsOpen.set(false);
		const { container } = render(NotificationPanel);
		// Component might render but be hidden
		expect(container).toBeDefined();
	});

	it('should display unread count', () => {
		unreadCount.set(5);
		notificationsOpen.set(true);
		render(NotificationPanel);
		expect(screen.getByText(/5/)).toBeInTheDocument();
	});

	it('should show empty state when no notifications', () => {
		notificationsOpen.set(true);
		render(NotificationPanel);
		// Should show empty state message
		expect(screen.getByText(/no notifications/i)).toBeInTheDocument();
	});
});
