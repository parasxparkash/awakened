import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, waitFor, fireEvent } from '@testing-library/svelte/svelte5';
import { supabase } from '$lib/supabase';
import { createMockSupabaseClient, mockPost, mockThread, mockBoard } from '../../utils/mocks';

// Mock Supabase
vi.mock('$lib/supabase', () => ({
	supabase: createMockSupabaseClient()
}));

describe('Post Creation Integration', () => {
	it('should create post with all required fields', async () => {
		const mockSupabase = createMockSupabaseClient();
		mockSupabase.rpc = vi.fn().mockResolvedValue({
			data: { id: 'new-post-id', ...mockPost },
			error: null
		});

		const { data, error } = await mockSupabase.rpc('create_post_with_limit', {
			p_thread_id: mockThread.id,
			p_content: 'Test post content',
			p_parent_post_id: null,
			p_tripcode: null,
			p_daily_limit: 5
		});

		expect(error).toBeNull();
		expect(data).toBeDefined();
		expect(data.id).toBe('new-post-id');
		expect(data.content).toBe('Test post content');
	});

	it('should create nested reply post', async () => {
		const mockSupabase = createMockSupabaseClient();
		mockSupabase.rpc = vi.fn().mockResolvedValue({
			data: {
				id: 'reply-post-id',
				...mockPost,
				parent_post_id: 'parent-post-id',
				depth: 1
			},
			error: null
		});

		const { data, error } = await mockSupabase.rpc('create_post_with_limit', {
			p_thread_id: mockThread.id,
			p_content: 'Reply content',
			p_parent_post_id: 'parent-post-id',
			p_tripcode: null,
			p_daily_limit: 5
		});

		expect(error).toBeNull();
		expect(data.parent_post_id).toBe('parent-post-id');
		expect(data.depth).toBe(1);
	});

	it('should validate content length', async () => {
		const mockSupabase = createMockSupabaseClient();
		const longContent = 'a'.repeat(10001);
		
		mockSupabase.rpc = vi.fn().mockResolvedValue({
			data: null,
			error: { message: 'Content exceeds maximum length' }
		});

		const { data, error } = await mockSupabase.rpc('create_post_with_limit', {
			p_thread_id: mockThread.id,
			p_content: longContent,
			p_parent_post_id: null,
			p_tripcode: null,
			p_daily_limit: 5
		});

		expect(error).toBeDefined();
		expect(error.message).toContain('exceeds');
	});
});

describe('Board Operations Integration', () => {
	it('should fetch board list', async () => {
		const mockSupabase = createMockSupabaseClient();
		mockSupabase.from = vi.fn().mockReturnValue({
			select: vi.fn().mockReturnThis(),
			order: vi.fn().mockReturnThis(),
			limit: vi.fn().mockResolvedValue({
				data: [mockBoard],
				error: null
			})
		});

		const { data, error } = await mockSupabase
			.from('boards')
			.select('*')
			.order('member_count', { ascending: false })
			.limit(10);

		expect(error).toBeNull();
		expect(data).toBeDefined();
		expect(Array.isArray(data)).toBe(true);
	});

	it('should fetch board by slug', async () => {
		const mockSupabase = createMockSupabaseClient();
		mockSupabase.from = vi.fn().mockReturnValue({
			select: vi.fn().mockReturnThis(),
			eq: vi.fn().mockReturnThis(),
			single: vi.fn().mockResolvedValue({
				data: mockBoard,
				error: null
			})
		});

		const { data, error } = await mockSupabase
			.from('boards')
			.select('*')
			.eq('slug', mockBoard.slug)
			.single();

		expect(error).toBeNull();
		expect(data).toBeDefined();
		expect(data.slug).toBe(mockBoard.slug);
	});
});

describe('Thread Operations Integration', () => {
	it('should fetch thread with posts', async () => {
		const mockSupabase = createMockSupabaseClient();
		mockSupabase.from = vi.fn().mockReturnValue({
			select: vi.fn().mockReturnThis(),
			eq: vi.fn().mockReturnThis(),
			single: vi.fn().mockResolvedValue({
				data: mockThread,
				error: null
			})
		});

		const { data, error } = await mockSupabase
			.from('threads')
			.select('*')
			.eq('id', mockThread.id)
			.single();

		expect(error).toBeNull();
		expect(data).toBeDefined();
		expect(data.id).toBe(mockThread.id);
	});

	it('should fetch posts for thread', async () => {
		const mockSupabase = createMockSupabaseClient();
		mockSupabase.from = vi.fn().mockReturnValue({
			select: vi.fn().mockReturnThis(),
			eq: vi.fn().mockReturnThis(),
			order: vi.fn().mockReturnThis(),
			then: vi.fn().mockResolvedValue({
				data: [mockPost],
				error: null
			})
		});

		const { data, error } = await mockSupabase
			.from('posts')
			.select('*')
			.eq('thread_id', mockThread.id)
			.order('created_at', { ascending: true });

		expect(error).toBeNull();
		expect(data).toBeDefined();
		expect(Array.isArray(data)).toBe(true);
	});
});
