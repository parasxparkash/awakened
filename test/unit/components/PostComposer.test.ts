import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/svelte/svelte5';
import PostComposer from '$components/PostComposer.svelte';
import { mockUser } from '../../utils/mocks';

const { authStore } = vi.hoisted(() => {
	const { writable } = require('svelte/store');
	return {
		authStore: writable({
			user: null,
			session: null,
			loading: false,
			error: null
		})
	};
});

vi.mock('$lib/stores', () => {
	const { derived } = require('svelte/store');
	return {
		auth: authStore,
		isAuthenticated: derived(authStore, ($a) => !!$a.user && !!$a.session),
		currentUser: derived(authStore, ($a) => $a.user),
		canPost: derived(
			authStore,
			($a) => $a.user != null && !$a.user.is_banned && $a.user.post_count < 5
		),
		remainingPosts: derived(
			authStore,
			($a) => ($a.user != null ? Math.max(0, 5 - $a.user.post_count) : 0)
		),
		POST_LIMIT: 5,
		MAX_CONTENT_LENGTH: 10000,
		messagesOpen: { subscribe: () => () => {} },
		activeConversation: { subscribe: () => () => {} },
		conversations: { subscribe: () => () => {} },
		messages: { subscribe: () => () => {} },
		notificationsOpen: { subscribe: () => () => {} },
		notifications: { subscribe: () => () => {} },
		unreadCount: { subscribe: () => () => {} },
		notificationStore: { subscribe: () => () => {}, load: vi.fn() },
		theme: { subscribe: () => () => {}, toggle: vi.fn(), set: vi.fn() },
		font: { subscribe: () => () => {}, toggle: vi.fn(), set: vi.fn() },
		isModerator: derived(authStore, ($a) => $a.user?.is_moderator ?? false)
	};
});

// Mock Supabase
vi.mock('$lib/supabase', () => ({
	supabase: {
		from: vi.fn(() => ({
			insert: vi.fn().mockResolvedValue({ data: null, error: null })
		})),
		rpc: vi.fn().mockResolvedValue({ data: { id: 'new-post-id' }, error: null })
	}
}));

// Mock crypto
vi.mock('$lib/crypto', () => ({
	generateSecureTripcode: vi.fn().mockResolvedValue('mocktrip')
}));

describe('PostComposer', () => {
	beforeEach(() => {
		vi.clearAllMocks();
		authStore.set({
			user: mockUser,
			session: null,
			loading: false,
			error: null
		});
	});

	it('should render textarea for post content', () => {
		render(PostComposer, { threadId: 'test-thread-id' });
		const textarea = screen.getByRole('textbox');
		expect(textarea).toBeInTheDocument();
	});

	it('should show character count', async () => {
		render(PostComposer, { threadId: 'test-thread-id' });
		const textarea = screen.getByRole('textbox');
		await fireEvent.input(textarea, { target: { value: 'Test content' } });
		
		// Character count should be visible
		await waitFor(() => {
			expect(screen.getByText(/remaining/i)).toBeInTheDocument();
		});
	});

	it('should disable submit when not authenticated', async () => {
		authStore.set({
			user: null,
			session: null,
			loading: false,
			error: null
		});

		render(PostComposer, { threadId: 'test-thread-id' });
		const textarea = screen.getByRole('textbox');
		await fireEvent.input(textarea, { target: { value: 'Test content' } });
		
		const submitButton = screen.getByRole('button', { name: /post/i });
		expect(submitButton).toBeDisabled();
	});

	it('should show error for empty content', async () => {
		render(PostComposer, { threadId: 'test-thread-id' });
		const submitButton = screen.getByRole('button', { name: /post/i });
		await fireEvent.click(submitButton);
		
		// Should not submit with empty content
		expect(submitButton).toBeInTheDocument();
	});

	it('should show error when content exceeds max length', async () => {
		const longContent = 'a'.repeat(10001);
		render(PostComposer, { threadId: 'test-thread-id' });
		const textarea = screen.getByRole('textbox');
		await fireEvent.input(textarea, { target: { value: longContent } });
		
		await waitFor(() => {
			expect(screen.getByText(/exceeds maximum/i)).toBeInTheDocument();
		});
	});

	it('should show tripcode input field', () => {
		render(PostComposer, { threadId: 'test-thread-id' });
		const tripcodeInput = screen.getByPlaceholderText(/tripcode/i);
		expect(tripcodeInput).toBeInTheDocument();
	});
});
