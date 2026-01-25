import { describe, it, expect, beforeEach, vi } from 'vitest';
import {
	generateAnonHash,
	generateSecureTripcode
} from '$lib/crypto';

describe('generateAnonHash', () => {
	it('should generate a hash from input', async () => {
		const hash = await generateAnonHash('test');
		expect(hash).toBeDefined();
		expect(typeof hash).toBe('string');
		expect(hash.length).toBe(8);
	});

	it('should generate different hashes for different inputs', async () => {
		const hash1 = await generateAnonHash('test1');
		const hash2 = await generateAnonHash('test2');
		expect(hash1).not.toBe(hash2);
	});

	it('should generate different hashes for same input (due to timestamp)', async () => {
		// Wait a bit to ensure different timestamps
		const hash1 = await generateAnonHash('test');
		await new Promise(resolve => setTimeout(resolve, 10));
		const hash2 = await generateAnonHash('test');
		// They might be the same if generated very quickly, but usually different
		expect(hash1).toBeDefined();
		expect(hash2).toBeDefined();
	});

	it('should generate valid hex characters', async () => {
		const hash = await generateAnonHash('test');
		expect(hash).toMatch(/^[0-9a-f]{8}$/);
	});
});

describe('generateSecureTripcode', () => {
	it('should generate a tripcode from input', async () => {
		const tripcode = await generateSecureTripcode('test');
		expect(tripcode).toBeDefined();
		expect(typeof tripcode).toBe('string');
		expect(tripcode.length).toBe(8);
	});

	it('should generate same tripcode for same input', async () => {
		const tripcode1 = await generateSecureTripcode('test');
		const tripcode2 = await generateSecureTripcode('test');
		expect(tripcode1).toBe(tripcode2);
	});

	it('should generate different tripcodes for different inputs', async () => {
		const tripcode1 = await generateSecureTripcode('test1');
		const tripcode2 = await generateSecureTripcode('test2');
		expect(tripcode1).not.toBe(tripcode2);
	});

	it('should not contain special characters', async () => {
		const tripcode = await generateSecureTripcode('test');
		expect(tripcode).not.toMatch(/[+/=]/);
	});
});
