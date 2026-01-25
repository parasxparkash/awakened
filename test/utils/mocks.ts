/**
 * Mock utilities for testing
 */

import { vi } from 'vitest';
import type { SupabaseClient } from '@supabase/supabase-js';

/**
 * Create a mock Supabase client
 */
export function createMockSupabaseClient(): Partial<SupabaseClient> {
	return {
		auth: {
			getSession: vi.fn().mockResolvedValue({
				data: { session: null },
				error: null
			}),
			signInWithPassword: vi.fn(),
			signUp: vi.fn(),
			signOut: vi.fn(),
			onAuthStateChange: vi.fn(),
			resetPasswordForEmail: vi.fn(),
			updateUser: vi.fn()
		} as any,
		from: vi.fn().mockReturnValue({
			select: vi.fn().mockReturnThis(),
			insert: vi.fn().mockReturnThis(),
			update: vi.fn().mockReturnThis(),
			delete: vi.fn().mockReturnThis(),
			upsert: vi.fn().mockReturnThis(),
			eq: vi.fn().mockReturnThis(),
			neq: vi.fn().mockReturnThis(),
			gt: vi.fn().mockReturnThis(),
			gte: vi.fn().mockReturnThis(),
			lt: vi.fn().mockReturnThis(),
			lte: vi.fn().mockReturnThis(),
			like: vi.fn().mockReturnThis(),
			ilike: vi.fn().mockReturnThis(),
			is: vi.fn().mockReturnThis(),
			in: vi.fn().mockReturnThis(),
			contains: vi.fn().mockReturnThis(),
			containedBy: vi.fn().mockReturnThis(),
			rangeGt: vi.fn().mockReturnThis(),
			rangeGte: vi.fn().mockReturnThis(),
			rangeLt: vi.fn().mockReturnThis(),
			rangeLte: vi.fn().mockReturnThis(),
			rangeAdjacent: vi.fn().mockReturnThis(),
			overlaps: vi.fn().mockReturnThis(),
			textSearch: vi.fn().mockReturnThis(),
			match: vi.fn().mockReturnThis(),
			not: vi.fn().mockReturnThis(),
			or: vi.fn().mockReturnThis(),
			filter: vi.fn().mockReturnThis(),
			order: vi.fn().mockReturnThis(),
			limit: vi.fn().mockReturnThis(),
			range: vi.fn().mockReturnThis(),
			abortSignal: vi.fn().mockReturnThis(),
			single: vi.fn().mockResolvedValue({ data: null, error: null }),
			maybeSingle: vi.fn().mockResolvedValue({ data: null, error: null }),
			then: vi.fn().mockResolvedValue({ data: [], error: null })
		}),
		rpc: vi.fn().mockResolvedValue({ data: null, error: null })
	} as any;
}

/**
 * Mock user data
 */
export const mockUser = {
	id: 'test-user-id',
	username: 'testuser',
	email: 'test@example.com',
	anon_hash: 'abc12345',
	is_moderator: false,
	is_banned: false,
	post_count: 0,
	created_at: new Date().toISOString()
};

/**
 * Mock session data
 */
export const mockSession = {
	access_token: 'mock-access-token',
	refresh_token: 'mock-refresh-token',
	expires_in: 3600,
	expires_at: Date.now() + 3600000,
	token_type: 'bearer',
	user: {
		id: mockUser.id,
		email: mockUser.email,
		user_metadata: {
			username: mockUser.username
		}
	}
};

/**
 * Mock post data
 */
export const mockPost = {
	id: 'test-post-id',
	thread_id: 'test-thread-id',
	content: 'Test post content',
	anon_hash: 'abc12345',
	tripcode: null,
	created_at: new Date().toISOString(),
	is_hidden: false,
	user_id: mockUser.id
};

/**
 * Mock thread data
 */
export const mockThread = {
	id: 'test-thread-id',
	board_slug: 'test-board',
	title: 'Test Thread',
	created_at: new Date().toISOString(),
	user_id: mockUser.id,
	post_count: 1
};

/**
 * Mock board data
 */
export const mockBoard = {
	slug: 'test-board',
	name: 'Test Board',
	description: 'A test board',
	member_count: 100,
	created_at: new Date().toISOString()
};
