import { describe, it, expect, beforeEach, vi, afterEach } from 'vitest';
import {
	isValidEmail,
	validatePassword,
	validateUsername
} from '$lib/auth';
import { vi } from 'vitest';

describe('isValidEmail', () => {
	it('should return false for null or undefined', () => {
		expect(isValidEmail(null as any)).toBe(false);
		expect(isValidEmail(undefined as any)).toBe(false);
		expect(isValidEmail('')).toBe(false);
	});

	it('should return false for emails longer than 254 characters', () => {
		const longEmail = 'a'.repeat(250) + '@example.com';
		expect(isValidEmail(longEmail)).toBe(false);
	});

	it('should validate correct email formats', () => {
		expect(isValidEmail('test@example.com')).toBe(true);
		expect(isValidEmail('user.name@example.co.uk')).toBe(true);
		expect(isValidEmail('user+tag@example.com')).toBe(true);
		expect(isValidEmail('user_name@example-domain.com')).toBe(true);
	});

	it('should reject invalid email formats', () => {
		expect(isValidEmail('notanemail')).toBe(false);
		expect(isValidEmail('@example.com')).toBe(false);
		expect(isValidEmail('user@')).toBe(false);
		expect(isValidEmail('user @example.com')).toBe(false);
		expect(isValidEmail('user@example')).toBe(false);
	});
});

describe('validatePassword', () => {
	it('should require minimum 8 characters', () => {
		const result = validatePassword('Short1!');
		expect(result.isValid).toBe(false);
		expect(result.errors).toContain('Password must be at least 8 characters');
	});

	it('should reject passwords longer than 128 characters', () => {
		const longPassword = 'A'.repeat(129) + '1!';
		const result = validatePassword(longPassword);
		expect(result.isValid).toBe(false);
		expect(result.errors).toContain('Password must be less than 128 characters');
	});

	it('should require uppercase letter', () => {
		const result = validatePassword('lowercase1!');
		expect(result.isValid).toBe(false);
		expect(result.errors).toContain('Password must contain at least one uppercase letter');
	});

	it('should require lowercase letter', () => {
		const result = validatePassword('UPPERCASE1!');
		expect(result.isValid).toBe(false);
		expect(result.errors).toContain('Password must contain at least one lowercase letter');
	});

	it('should require number', () => {
		const result = validatePassword('NoNumbers!');
		expect(result.isValid).toBe(false);
		expect(result.errors).toContain('Password must contain at least one number');
	});

	it('should require special character', () => {
		const result = validatePassword('NoSpecial123');
		expect(result.isValid).toBe(false);
		expect(result.errors).toContain('Password must contain at least one special character');
	});

	it('should validate correct passwords', () => {
		const result = validatePassword('ValidPass123!');
		expect(result.isValid).toBe(true);
		expect(result.errors.length).toBe(0);
	});

	it('should return multiple errors for invalid passwords', () => {
		const result = validatePassword('short');
		expect(result.isValid).toBe(false);
		expect(result.errors.length).toBeGreaterThan(1);
	});
});

describe('validateUsername', () => {
	it('should require username', () => {
		const result = validateUsername('');
		expect(result.isValid).toBe(false);
		expect(result.error).toBe('Username is required');
	});

	it('should require minimum 3 characters', () => {
		const result = validateUsername('ab');
		expect(result.isValid).toBe(false);
		expect(result.error).toBe('Username must be at least 3 characters');
	});

	it('should reject usernames longer than 20 characters', () => {
		const longUsername = 'a'.repeat(21);
		const result = validateUsername(longUsername);
		expect(result.isValid).toBe(false);
		expect(result.error).toBe('Username must be 20 characters or less');
	});

	it('should only allow alphanumeric and underscore', () => {
		const result1 = validateUsername('test-user');
		expect(result1.isValid).toBe(false);
		expect(result1.error).toBe('Username can only contain letters, numbers, and underscores');

		const result2 = validateUsername('test.user');
		expect(result2.isValid).toBe(false);

		const result3 = validateUsername('test@user');
		expect(result3.isValid).toBe(false);
	});

	it('should reject usernames starting with number', () => {
		const result = validateUsername('123test');
		expect(result.isValid).toBe(false);
		expect(result.error).toBe('Username cannot start with a number');
	});

	it('should reject reserved usernames', () => {
		const reserved = ['admin', 'moderator', 'mod', 'system', 'support', 'help', 'root', 'null', 'undefined'];
		reserved.forEach(username => {
			const result = validateUsername(username);
			expect(result.isValid).toBe(false);
			expect(result.error).toBe('This username is reserved');
		});
	});

	it('should validate correct usernames', () => {
		expect(validateUsername('testuser').isValid).toBe(true);
		expect(validateUsername('test_user').isValid).toBe(true);
		expect(validateUsername('test123').isValid).toBe(true);
		expect(validateUsername('TestUser').isValid).toBe(true);
	});
});
