import { describe, it, expect, beforeEach, vi } from 'vitest';
import { get } from 'svelte/store';
import { theme, font } from '$lib/stores';
import { TAG_COLORS, getTagColor, DEFAULT_BOARDS, DEFAULT_TAGS, POSTS_PER_PAGE } from '$lib/constants';

describe('theme store', () => {
	beforeEach(() => {
		theme.set('dark');
	});

	it('should initialize with dark theme', () => {
		expect(get(theme)).toBe('dark');
	});

	it('should toggle between light and dark', () => {
		theme.toggle();
		expect(get(theme)).toBe('light');
		theme.toggle();
		expect(get(theme)).toBe('dark');
	});

	it('should set theme directly', () => {
		theme.set('light');
		expect(get(theme)).toBe('light');
		theme.set('dark');
		expect(get(theme)).toBe('dark');
	});
});

describe('font store', () => {
	beforeEach(() => {
		// Mock localStorage
		const localStorageMock = {
			getItem: vi.fn(() => null),
			setItem: vi.fn(),
			removeItem: vi.fn(),
			clear: vi.fn()
		};
		global.localStorage = localStorageMock as any;
	});

	it('should initialize with default font', () => {
		// Note: This test may need adjustment based on actual implementation
		// The font store checks localStorage on init
		const currentFont = get(font);
		expect(['default', 'monospace']).toContain(currentFont);
	});

	it('should toggle between default and monospace', () => {
		font.set('default');
		font.toggle();
		expect(get(font)).toBe('monospace');
		font.toggle();
		expect(get(font)).toBe('default');
	});
});

describe('constants', () => {
	describe('TAG_COLORS', () => {
		it('should have 8 colors', () => {
			expect(TAG_COLORS.length).toBe(8);
		});

		it('should contain valid hex colors', () => {
			TAG_COLORS.forEach(color => {
				expect(color).toMatch(/^#[0-9a-f]{6}$/i);
			});
		});
	});

	describe('getTagColor', () => {
		it('should return a color from TAG_COLORS', () => {
			const color = getTagColor(0);
			expect(TAG_COLORS).toContain(color);
		});

		it('should cycle through colors', () => {
			const color0 = getTagColor(0);
			const color8 = getTagColor(8);
			expect(color0).toBe(color8);
		});

		it('should handle negative indices', () => {
			const color = getTagColor(-1);
			expect(TAG_COLORS).toContain(color);
		});
	});

	describe('DEFAULT_BOARDS', () => {
		it('should have default boards', () => {
			expect(DEFAULT_BOARDS.length).toBeGreaterThan(0);
		});

		it('should have required properties', () => {
			DEFAULT_BOARDS.forEach(board => {
				expect(board).toHaveProperty('slug');
				expect(board).toHaveProperty('description');
				expect(board).toHaveProperty('member_count');
			});
		});
	});

	describe('DEFAULT_TAGS', () => {
		it('should have default tags', () => {
			expect(DEFAULT_TAGS.length).toBeGreaterThan(0);
		});

		it('should have required properties', () => {
			DEFAULT_TAGS.forEach(tag => {
				expect(tag).toHaveProperty('name');
				expect(tag).toHaveProperty('usage_count');
			});
		});
	});

	describe('POSTS_PER_PAGE', () => {
		it('should be a positive number', () => {
			expect(POSTS_PER_PAGE).toBeGreaterThan(0);
			expect(POSTS_PER_PAGE).toBe(20);
		});
	});
});
