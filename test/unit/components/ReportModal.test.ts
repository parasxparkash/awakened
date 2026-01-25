import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen } from '@testing-library/svelte/svelte5';
import ReportModal from '$components/ReportModal.svelte';

describe('ReportModal', () => {
	it('should render report form when open', () => {
		render(ReportModal, { open: true, postId: 'test-post-id' });
		expect(screen.getByText(/report/i)).toBeInTheDocument();
	});

	it('should have report reason options', () => {
		render(ReportModal, { open: true, postId: 'test-post-id' });
		// Check for common report reasons
		expect(screen.getByText(/spam/i) || screen.getByText(/harassment/i)).toBeDefined();
	});

	it('should have submit button', () => {
		render(ReportModal, { open: true, postId: 'test-post-id' });
		const submitButton = screen.getByRole('button', { name: /submit/i });
		expect(submitButton).toBeInTheDocument();
	});

	it('should have cancel/close button', () => {
		render(ReportModal, { open: true, postId: 'test-post-id' });
		const cancelButton = screen.getByRole('button', { name: /cancel|close/i });
		expect(cancelButton).toBeInTheDocument();
	});
});
