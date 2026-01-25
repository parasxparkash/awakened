import { describe, it, expect, beforeEach, vi } from 'vitest';
import {
	formatTime,
	formatTimeDetailed,
	formatTimeAgo,
	formatMemberCount,
	generateTripcode
} from '$lib/utils';

describe('formatTime', () => {
	it('should return "now" for null or undefined', () => {
		expect(formatTime(null)).toBe('now');
		expect(formatTime(undefined as any)).toBe('now');
	});

	it('should return "now" for current time', () => {
		const now = new Date();
		expect(formatTime(now.toISOString())).toBe('now');
	});

	it('should format seconds correctly', () => {
		const date = new Date(Date.now() - 30 * 1000);
		expect(formatTime(date.toISOString())).toBe('30s');
	});

	it('should format minutes correctly', () => {
		const date = new Date(Date.now() - 5 * 60 * 1000);
		expect(formatTime(date.toISOString())).toBe('5m');
	});

	it('should format hours correctly', () => {
		const date = new Date(Date.now() - 2 * 60 * 60 * 1000);
		expect(formatTime(date.toISOString())).toBe('2h');
	});

	it('should format days correctly', () => {
		const date = new Date(Date.now() - 3 * 24 * 60 * 60 * 1000);
		expect(formatTime(date.toISOString())).toBe('3d');
	});

	it('should handle future dates as "now"', () => {
		const future = new Date(Date.now() + 1000 * 1000);
		expect(formatTime(future.toISOString())).toBe('now');
	});
});

describe('formatTimeDetailed', () => {
	it('should return "now" for null or undefined', () => {
		expect(formatTimeDetailed(null)).toBe('now');
	});

	it('should format seconds correctly', () => {
		const date = new Date(Date.now() - 45 * 1000);
		expect(formatTimeDetailed(date.toISOString())).toBe('45s');
	});

	it('should format minutes with seconds', () => {
		const date = new Date(Date.now() - (5 * 60 + 30) * 1000);
		expect(formatTimeDetailed(date.toISOString())).toBe('5m 30s');
	});

	it('should format hours with minutes', () => {
		const date = new Date(Date.now() - (2 * 3600 + 15 * 60) * 1000);
		expect(formatTimeDetailed(date.toISOString())).toBe('2h 15m');
	});

	it('should format days with hours', () => {
		const date = new Date(Date.now() - (3 * 86400 + 4 * 3600) * 1000);
		expect(formatTimeDetailed(date.toISOString())).toBe('3d 4h');
	});
});

describe('formatTimeAgo', () => {
	it('should return "now" for very recent times', () => {
		const date = new Date(Date.now() - 30 * 1000);
		expect(formatTimeAgo(date.toISOString())).toBe('just now');
	});

	it('should format minutes ago', () => {
		const date = new Date(Date.now() - 5 * 60 * 1000);
		expect(formatTimeAgo(date.toISOString())).toBe('5m ago');
	});

	it('should format hours ago', () => {
		const date = new Date(Date.now() - 2 * 60 * 60 * 1000);
		expect(formatTimeAgo(date.toISOString())).toBe('2h ago');
	});

	it('should format days ago', () => {
		const date = new Date(Date.now() - 3 * 24 * 60 * 60 * 1000);
		expect(formatTimeAgo(date.toISOString())).toBe('3d ago');
	});

	it('should return date string for old dates', () => {
		const date = new Date(Date.now() - 10 * 24 * 60 * 60 * 1000);
		const result = formatTimeAgo(date.toISOString());
		expect(result).toMatch(/\d+\/\d+\/\d+/);
	});
});

describe('formatMemberCount', () => {
	it('should return "0" for null or zero', () => {
		expect(formatMemberCount(null)).toBe('0');
		expect(formatMemberCount(0)).toBe('0');
	});

	it('should return number as string for values less than 1000', () => {
		expect(formatMemberCount(100)).toBe('100');
		expect(formatMemberCount(999)).toBe('999');
	});

	it('should format thousands with "k" suffix', () => {
		expect(formatMemberCount(1000)).toBe('1.0k');
		expect(formatMemberCount(1500)).toBe('1.5k');
		expect(formatMemberCount(1234)).toBe('1.2k');
	});
});

describe('generateTripcode', () => {
	it('should generate a tripcode from input', () => {
		const result = generateTripcode('test');
		expect(result).toBeDefined();
		expect(typeof result).toBe('string');
		expect(result.length).toBeLessThanOrEqual(6);
	});

	it('should generate different tripcodes for different inputs', () => {
		const result1 = generateTripcode('test1');
		const result2 = generateTripcode('test2');
		expect(result1).not.toBe(result2);
	});
});
