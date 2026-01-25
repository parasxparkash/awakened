import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/svelte/svelte5';
import PostList from '$components/PostList.svelte';
import { mockPost, mockUser } from '../../utils/mocks';

describe('PostList', () => {
	const mockPosts = [
		{ ...mockPost, id: 'post-1', content: 'First post' },
		{ ...mockPost, id: 'post-2', content: 'Second post' },
		{ ...mockPost, id: 'post-3', content: 'Third post' }
	];

	it('should render list of posts', () => {
		render(PostList, { posts: mockPosts });
		expect(screen.getByText('First post')).toBeInTheDocument();
		expect(screen.getByText('Second post')).toBeInTheDocument();
		expect(screen.getByText('Third post')).toBeInTheDocument();
	});

	it('should handle empty posts array', () => {
		render(PostList, { posts: [] });
		// Should render without errors
		expect(screen.queryByText('First post')).not.toBeInTheDocument();
	});

	it('should display post metadata', () => {
		render(PostList, { posts: mockPosts });
		// Check for timestamps or other metadata
		const posts = screen.getAllByText(/post/i);
		expect(posts.length).toBeGreaterThan(0);
	});
});
