import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, waitFor } from '@testing-library/svelte/svelte5';
import { auth } from '$lib/stores';
import { createMockSupabaseClient, mockUser, mockSession } from '../../utils/mocks';

// Mock Supabase
vi.mock('$lib/supabase', () => ({
	supabase: createMockSupabaseClient()
}));

describe('Authentication Integration', () => {
	beforeEach(() => {
		vi.clearAllMocks();
		auth.set({
			user: null,
			session: null,
			loading: false,
			error: null
		});
	});

	describe('Sign Up Flow', () => {
		it('should sign up user with valid credentials', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.auth.signUp = vi.fn().mockResolvedValue({
				data: {
					user: {
						id: mockUser.id,
						email: mockUser.email,
						user_metadata: { username: mockUser.username }
					},
					session: mockSession
				},
				error: null
			});

			mockSupabase.from = vi.fn().mockReturnValue({
				select: vi.fn().mockReturnThis(),
				eq: vi.fn().mockReturnThis(),
				single: vi.fn().mockResolvedValue({
					data: null,
					error: { code: 'PGRST116' } // Not found
				}),
				upsert: vi.fn().mockReturnThis(),
				onConflict: vi.fn().mockReturnThis(),
				select: vi.fn().mockReturnThis(),
				single: vi.fn().mockResolvedValue({
					data: mockUser,
					error: null
				})
			});

			const result = await auth.signup(
				mockUser.email,
				'ValidPass123!',
				mockUser.username
			);

			expect(result.success).toBe(true);
		});

		it('should reject sign up with invalid email', async () => {
			const result = await auth.signup('invalid-email', 'ValidPass123!', 'testuser');
			expect(result.success).toBe(false);
			expect(result.error).toContain('email');
		});

		it('should reject sign up with weak password', async () => {
			const result = await auth.signup(mockUser.email, 'weak', 'testuser');
			expect(result.success).toBe(false);
			expect(result.error).toContain('Password');
		});
	});

	describe('Login Flow', () => {
		it('should login user with valid credentials', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.auth.signInWithPassword = vi.fn().mockResolvedValue({
				data: {
					user: {
						id: mockUser.id,
						email: mockUser.email
					},
					session: mockSession
				},
				error: null
			});

			mockSupabase.from = vi.fn().mockReturnValue({
				select: vi.fn().mockReturnThis(),
				eq: vi.fn().mockReturnThis(),
				maybeSingle: vi.fn().mockResolvedValue({
					data: mockUser,
					error: null
				}),
				update: vi.fn().mockReturnThis(),
				eq: vi.fn().mockResolvedValue({
					data: null,
					error: null
				})
			});

			const result = await auth.login(mockUser.email, 'ValidPass123!');
			expect(result.success).toBe(true);
		});

		it('should reject login with invalid credentials', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.auth.signInWithPassword = vi.fn().mockResolvedValue({
				data: { user: null, session: null },
				error: { message: 'Invalid email or password' }
			});

			const result = await auth.login('wrong@example.com', 'wrongpass');
			expect(result.success).toBe(false);
			expect(result.error).toBeDefined();
		});
	});

	describe('Logout Flow', () => {
		it('should logout user', async () => {
			const mockSupabase = createMockSupabaseClient();
			mockSupabase.auth.signOut = vi.fn().mockResolvedValue({
				error: null
			});

			auth.set({
				user: mockUser,
				session: mockSession,
				loading: false,
				error: null
			});

			await auth.logout();

			const state = auth;
			// State should be cleared after logout
			expect(mockSupabase.auth.signOut).toHaveBeenCalled();
		});
	});
});
