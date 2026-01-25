import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/svelte/svelte5';
import ThreadList from '$components/ThreadList.svelte';
import { mockThread } from '../../utils/mocks';

describe('ThreadList', () => {
	const mockThreads = [
		{ ...mockThread, id: 'thread-1', title: 'Thread 1', post_count: 10 },
		{ ...mockThread, id: 'thread-2', title: 'Thread 2', post_count: 5 },
		{ ...mockThread, id: 'thread-3', title: 'Thread 3', post_count: 20 }
	];

	it('should render list of threads', () => {
		render(ThreadList, { threads: mockThreads });
		expect(screen.getByText('Thread 1')).toBeInTheDocument();
		expect(screen.getByText('Thread 2')).toBeInTheDocument();
		expect(screen.getByText('Thread 3')).toBeInTheDocument();
	});

	it('should display post counts', () => {
		render(ThreadList, { threads: mockThreads });
		expect(screen.getByText(/10/)).toBeInTheDocument();
		expect(screen.getByText(/5/)).toBeInTheDocument();
		expect(screen.getByText(/20/)).toBeInTheDocument();
	});

	it('should handle empty threads array', () => {
		render(ThreadList, { threads: [] });
		// Should render without errors
		expect(screen.queryByText('Thread 1')).not.toBeInTheDocument();
	});

	it('should render thread links', () => {
		render(ThreadList, { threads: mockThreads });
		const links = screen.getAllByRole('link');
		expect(links.length).toBeGreaterThan(0);
	});
});
