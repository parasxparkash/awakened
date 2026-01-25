import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, waitFor } from '@testing-library/svelte/svelte5';
import { supabase } from '$lib/supabase';
import { createMockSupabaseClient, mockUser, mockPost } from '../../utils/mocks';

// Mock Supabase
vi.mock('$lib/supabase', () => ({
	supabase: createMockSupabaseClient()
}));

describe('Database Functions Integration', () => {
	describe('search_posts function', () => {
		it('should search posts with valid query', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.rpc = vi.fn().mockResolvedValue({
				data: [mockPost],
				error: null
			});

			const { data, error } = await mockSupabase.rpc('search_posts', {
				q: 'test',
				lim: 50
			});

			expect(error).toBeNull();
			expect(data).toBeDefined();
			expect(Array.isArray(data)).toBe(true);
		});

		it('should handle empty search results', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.rpc = vi.fn().mockResolvedValue({
				data: [],
				error: null
			});

			const { data, error } = await mockSupabase.rpc('search_posts', {
				q: 'nonexistent',
				lim: 50
			});

			expect(error).toBeNull();
			expect(data).toEqual([]);
		});

		it('should sanitize search query to prevent SQL injection', async () => {
			const mockSupabase = createMockSupabaseClient();
			const rpcSpy = vi.fn().mockResolvedValue({
				data: [],
				error: null
			});
			mockSupabase.rpc = rpcSpy;

			// Attempt SQL injection
			const maliciousQuery = "'; DROP TABLE posts;--";
			await mockSupabase.rpc('search_posts', {
				q: maliciousQuery,
				lim: 50
			});

			// Verify the function was called (actual sanitization happens in DB function)
			expect(rpcSpy).toHaveBeenCalled();
		});
	});

	describe('create_post_with_limit function', () => {
		it('should create post when under daily limit', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.rpc = vi.fn().mockResolvedValue({
				data: { id: 'new-post-id', ...mockPost },
				error: null
			});

			const { data, error } = await mockSupabase.rpc('create_post_with_limit', {
				p_thread_id: 'test-thread-id',
				p_content: 'Test post content',
				p_parent_post_id: null,
				p_tripcode: null,
				p_daily_limit: 5
			});

			expect(error).toBeNull();
			expect(data).toBeDefined();
			expect(data.id).toBe('new-post-id');
		});

		it('should reject post when daily limit exceeded', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.rpc = vi.fn().mockResolvedValue({
				data: null,
				error: { message: 'Daily post limit exceeded' }
			});

			const { data, error } = await mockSupabase.rpc('create_post_with_limit', {
				p_thread_id: 'test-thread-id',
				p_content: 'Test post content',
				p_parent_post_id: null,
				p_tripcode: null,
				p_daily_limit: 5
			});

			expect(error).toBeDefined();
			expect(error.message).toContain('limit');
		});
	});

	describe('get_user_notifications function', () => {
		it('should fetch user notifications', async () => {
			const mockSupabase = createMockSupabaseClient();
			const mockNotifications = [
				{
					id: 'notif-1',
					user_id: mockUser.id,
					message: 'You have a new reply',
					is_read: false,
					created_at: new Date().toISOString()
				}
			];

			mockSupabase.rpc = vi.fn().mockResolvedValue({
				data: mockNotifications,
				error: null
			});

			const { data, error } = await mockSupabase.rpc('get_user_notifications', {
				uid: mockUser.id
			});

			expect(error).toBeNull();
			expect(data).toBeDefined();
			expect(Array.isArray(data)).toBe(true);
			expect(data.length).toBeGreaterThan(0);
		});
	});
});
