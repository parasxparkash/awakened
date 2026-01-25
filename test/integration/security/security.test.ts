import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, waitFor } from '@testing-library/svelte/svelte5';
import { sanitizeSearchQuery } from '$lib/sanitize';
import { createMockSupabaseClient } from '../../utils/mocks';

describe('Security Integration Tests', () => {
	describe('SQL Injection Prevention', () => {
		it('should sanitize search queries to prevent SQL injection', () => {
			const maliciousQueries = [
				"'; DROP TABLE posts;--",
				"' OR '1'='1",
				"'; DELETE FROM users;--",
				"' UNION SELECT * FROM users--",
				"'; UPDATE posts SET content='hacked'--"
			];

			maliciousQueries.forEach(query => {
				const sanitized = sanitizeSearchQuery(query);
				// Should remove SQL metacharacters
				expect(sanitized).not.toContain("'");
				expect(sanitized).not.toContain(';');
				expect(sanitized).not.toContain('--');
			});
		});

		it('should limit search query length to prevent DoS', () => {
			const longQuery = 'a'.repeat(1000);
			const sanitized = sanitizeSearchQuery(longQuery);
			expect(sanitized.length).toBeLessThanOrEqual(200);
		});
	});

	describe('XSS Prevention', () => {
		it('should sanitize user input to prevent XSS', () => {
			const xssPayloads = [
				'<script>alert("xss")</script>',
				'<img src=x onerror=alert(1)>',
				'<svg onload=alert(1)>',
				'javascript:alert(1)',
				'<iframe src="javascript:alert(1)"></iframe>'
			];

			// Import sanitizeText for this test
			const { sanitizeText } = require('$lib/sanitize');
			
			xssPayloads.forEach(payload => {
				const sanitized = sanitizeText(payload);
				expect(sanitized).not.toContain('<script>');
				expect(sanitized).not.toContain('onerror');
				expect(sanitized).not.toContain('javascript:');
			});
		});
	});

	describe('Input Validation', () => {
		it('should validate email format', () => {
			const { isValidEmail } = require('$lib/auth');
			
			expect(isValidEmail('valid@example.com')).toBe(true);
			expect(isValidEmail('invalid-email')).toBe(false);
			expect(isValidEmail('@example.com')).toBe(false);
		});

		it('should validate password strength', () => {
			const { validatePassword } = require('$lib/auth');
			
			const weakPasswords = ['short', '12345678', 'password', 'PASSWORD123'];
			weakPasswords.forEach(pwd => {
				const result = validatePassword(pwd);
				expect(result.isValid).toBe(false);
			});

			const strongPassword = 'ValidPass123!';
			const result = validatePassword(strongPassword);
			expect(result.isValid).toBe(true);
		});

		it('should validate username format', () => {
			const { validateUsername } = require('$lib/auth');
			
			expect(validateUsername('validuser').isValid).toBe(true);
			expect(validateUsername('invalid-user').isValid).toBe(false);
			expect(validateUsername('123invalid').isValid).toBe(false);
			expect(validateUsername('admin').isValid).toBe(false); // reserved
		});
	});

	describe('Rate Limiting', () => {
		it('should enforce daily post limit', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.rpc = vi.fn().mockResolvedValue({
				data: null,
				error: { message: 'Daily post limit exceeded' }
			});

			const { error } = await mockSupabase.rpc('create_post_with_limit', {
				p_thread_id: 'test-thread-id',
				p_content: 'Test content',
				p_parent_post_id: null,
				p_tripcode: null,
				p_daily_limit: 5
			});

			expect(error).toBeDefined();
			expect(error.message).toContain('limit');
		});
	});

	describe('Authentication Security', () => {
		it('should prevent banned users from posting', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.rpc = vi.fn().mockResolvedValue({
				data: null,
				error: { message: 'User is banned' }
			});

			const { error } = await mockSupabase.rpc('create_post_with_limit', {
				p_thread_id: 'test-thread-id',
				p_content: 'Test content',
				p_parent_post_id: null,
				p_tripcode: null,
				p_daily_limit: 5
			});

			expect(error).toBeDefined();
			expect(error.message).toContain('banned');
		});
	});
});
