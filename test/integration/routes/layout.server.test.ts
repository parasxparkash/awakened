import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, waitFor } from '@testing-library/svelte/svelte5';
import { page } from '$app/stores';
import { load } from '$routes/+layout.server';
import { createMockSupabaseClient } from '../../utils/mocks';

// Mock Supabase
vi.mock('$lib/supabase', () => ({
	supabase: createMockSupabaseClient()
}));

describe('+layout.server', () => {
	it('should load boards and tags', async () => {
		const mockSupabase = createMockSupabaseClient();
		
		// Mock boards response
		(mockSupabase.from as any).mockReturnValueOnce({
			select: vi.fn().mockReturnThis(),
			order: vi.fn().mockReturnThis(),
			limit: vi.fn().mockResolvedValue({
				data: [
					{ slug: 'test-board', name: 'Test Board', member_count: 100 }
				],
				error: null
			})
		});

		// Mock tags response
		(mockSupabase.from as any).mockReturnValueOnce({
			select: vi.fn().mockReturnThis(),
			order: vi.fn().mockReturnThis(),
			limit: vi.fn().mockResolvedValue({
				data: [
					{ name: 'test-tag', usage_count: 50 }
				],
				error: null
			})
		});

		const result = await load({} as any);
		
		expect(result).toHaveProperty('boards');
		expect(result).toHaveProperty('tags');
		expect(Array.isArray(result.boards)).toBe(true);
		expect(Array.isArray(result.tags)).toBe(true);
	});

	it('should handle empty results', async () => {
		const mockSupabase = createMockSupabaseClient();
		
		(mockSupabase.from as any).mockReturnValue({
			select: vi.fn().mockReturnThis(),
			order: vi.fn().mockReturnThis(),
			limit: vi.fn().mockResolvedValue({
				data: [],
				error: null
			})
		});

		const result = await load({} as any);
		
		expect(result.boards).toEqual([]);
		expect(result.tags).toEqual([]);
	});

	it('should handle errors gracefully', async () => {
		const mockSupabase = createMockSupabaseClient();
		
		(mockSupabase.from as any).mockReturnValue({
			select: vi.fn().mockReturnThis(),
			order: vi.fn().mockReturnThis(),
			limit: vi.fn().mockResolvedValue({
				data: null,
				error: { message: 'Database error' }
			})
		});

		const result = await load({} as any);
		
		// Should return empty arrays on error
		expect(result.boards).toEqual([]);
		expect(result.tags).toEqual([]);
	});
});
