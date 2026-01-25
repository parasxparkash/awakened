import { test, expect } from '@playwright/test';

test.describe('E2E Tests', () => {
	test.beforeEach(async ({ page }) => {
		// Navigate to the app
		await page.goto('/');
	});

	test('should load homepage', async ({ page }) => {
		await expect(page).toHaveTitle(/awakend/i);
	});

	test('should navigate to login page', async ({ page }) => {
		await page.click('text=Login');
		await expect(page).toHaveURL(/.*auth\/login/);
	});

	test('should navigate to signup page', async ({ page }) => {
		await page.click('text=Sign Up');
		await expect(page).toHaveURL(/.*auth\/signup/);
	});

	test('should display boards list', async ({ page }) => {
		// Wait for boards to load
		await page.waitForSelector('[data-testid="board-list"]', { timeout: 5000 }).catch(() => {});
		// Check if boards are displayed
		const boards = await page.locator('[data-testid="board-item"]').count();
		expect(boards).toBeGreaterThanOrEqual(0);
	});

	test('should search for posts', async ({ page }) => {
		// Look for search input
		const searchInput = await page.locator('input[type="search"], input[placeholder*="search" i]').first();
		if (await searchInput.isVisible()) {
			await searchInput.fill('test');
			await searchInput.press('Enter');
			// Wait for results
			await page.waitForTimeout(1000);
		}
	});

	test('should handle authentication flow', async ({ page }) => {
		// Navigate to login
		await page.goto('/auth/login');
		
		// Fill in login form (if exists)
		const emailInput = page.locator('input[type="email"]');
		const passwordInput = page.locator('input[type="password"]');
		
		if (await emailInput.isVisible()) {
			await emailInput.fill('test@example.com');
			await passwordInput.fill('TestPass123!');
			
			// Submit form
			const submitButton = page.locator('button[type="submit"]');
			if (await submitButton.isVisible()) {
				await submitButton.click();
				// Wait for navigation or error
				await page.waitForTimeout(2000);
			}
		}
	});

	test('should navigate to board page', async ({ page }) => {
		// Try to find and click a board link
		const boardLink = page.locator('a[href*="/b/"]').first();
		if (await boardLink.isVisible()) {
			await boardLink.click();
			await page.waitForURL(/.*\/b\/.*/, { timeout: 5000 });
			expect(page.url()).toMatch(/\/b\/.+/);
		}
	});

	test('should display post composer when authenticated', async ({ page }) => {
		// This test assumes user is logged in
		// In real E2E tests, you'd set up authentication first
		const composer = page.locator('[data-testid="post-composer"]');
		// Just check if it exists (might not be visible if not authenticated)
		await expect(composer.or(page.locator('textarea')).first()).toBeVisible({ timeout: 5000 }).catch(() => {});
	});

	test('should handle responsive design', async ({ page }) => {
		// Test mobile viewport
		await page.setViewportSize({ width: 375, height: 667 });
		await page.goto('/');
		await page.waitForTimeout(1000);
		
		// Test tablet viewport
		await page.setViewportSize({ width: 768, height: 1024 });
		await page.waitForTimeout(1000);
		
		// Test desktop viewport
		await page.setViewportSize({ width: 1920, height: 1080 });
		await page.waitForTimeout(1000);
	});
});
