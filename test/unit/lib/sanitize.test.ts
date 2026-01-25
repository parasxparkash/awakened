import { describe, it, expect, beforeEach, vi } from 'vitest';
import {
	sanitizeText,
	sanitizeForDisplay,
	sanitizeSearchQuery,
	sanitizeUsername
} from '$lib/sanitize';

describe('sanitizeText', () => {
	it('should return empty string for null or undefined', () => {
		expect(sanitizeText(null)).toBe('');
		expect(sanitizeText(undefined)).toBe('');
	});

	it('should escape HTML tags', () => {
		expect(sanitizeText('<script>alert("xss")</script>')).toBe('&lt;script&gt;alert(&quot;xss&quot;)&lt;&#x2F;script&gt;');
		expect(sanitizeText('<div>test</div>')).toBe('&lt;div&gt;test&lt;&#x2F;div&gt;');
	});

	it('should escape special characters', () => {
		expect(sanitizeText('"quotes"')).toBe('&quot;quotes&quot;');
		expect(sanitizeText("'apostrophes'")).toBe('&#x27;apostrophes&#x27;');
		expect(sanitizeText('test/test')).toContain('&#x2F;');
	});

	it('should preserve plain text', () => {
		expect(sanitizeText('Hello World')).toBe('Hello World');
		expect(sanitizeText('123')).toBe('123');
	});
});

describe('sanitizeForDisplay', () => {
	it('should return empty string for null or undefined', () => {
		expect(sanitizeForDisplay(null)).toBe('');
		expect(sanitizeForDisplay(undefined)).toBe('');
	});

	it('should remove script tags', () => {
		const input = '<script>alert("xss")</script>Hello';
		expect(sanitizeForDisplay(input)).toBe('Hello');
	});

	it('should remove event handlers', () => {
		const input = '<div onclick="alert(1)">test</div>';
		expect(sanitizeForDisplay(input)).not.toContain('onclick');
	});

	it('should remove javascript: protocol', () => {
		const input = '<a href="javascript:alert(1)">link</a>';
		expect(sanitizeForDisplay(input)).not.toContain('javascript:');
	});

	it('should remove data:text/html', () => {
		const input = '<iframe src="data:text/html,<script>alert(1)</script>"></iframe>';
		expect(sanitizeForDisplay(input)).not.toContain('data:text/html');
	});
});

describe('sanitizeSearchQuery', () => {
	it('should return empty string for null or undefined', () => {
		expect(sanitizeSearchQuery('')).toBe('');
	});

	it('should trim whitespace', () => {
		expect(sanitizeSearchQuery('  test  ')).toBe('test');
	});

	it('should limit length to 200 characters', () => {
		const longQuery = 'a'.repeat(300);
		expect(sanitizeSearchQuery(longQuery).length).toBe(200);
	});

	it('should remove SQL injection patterns', () => {
		expect(sanitizeSearchQuery("test'; DROP TABLE posts;--")).not.toContain("'");
		expect(sanitizeSearchQuery("test'; DROP TABLE posts;--")).not.toContain(';');
		expect(sanitizeSearchQuery("test'; DROP TABLE posts;--")).not.toContain('--');
		expect(sanitizeSearchQuery('test/* comment */')).not.toContain('/*');
		expect(sanitizeSearchQuery('test/* comment */')).not.toContain('*/');
	});

	it('should preserve normal search queries', () => {
		expect(sanitizeSearchQuery('hello world')).toBe('hello world');
		expect(sanitizeSearchQuery('test123')).toBe('test123');
	});
});

describe('sanitizeUsername', () => {
	it('should return empty string for null or undefined', () => {
		expect(sanitizeUsername('')).toBe('');
	});

	it('should convert to lowercase', () => {
		expect(sanitizeUsername('TestUser')).toBe('testuser');
		expect(sanitizeUsername('TEST')).toBe('test');
	});

	it('should remove invalid characters', () => {
		expect(sanitizeUsername('test-user!@#')).toBe('testuser');
		expect(sanitizeUsername('test.user')).toBe('testuser');
	});

	it('should preserve alphanumeric and underscore', () => {
		expect(sanitizeUsername('test_user123')).toBe('test_user123');
	});

	it('should limit length to 20 characters', () => {
		const longUsername = 'a'.repeat(30);
		expect(sanitizeUsername(longUsername).length).toBe(20);
	});
});
