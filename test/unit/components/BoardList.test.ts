import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/svelte/svelte5';
import BoardList from '$components/BoardList.svelte';
import { mockBoard } from '../../utils/mocks';

describe('BoardList', () => {
	const mockBoards = [
		{ ...mockBoard, slug: 'board1', name: 'Board 1', member_count: 100 },
		{ ...mockBoard, slug: 'board2', name: 'Board 2', member_count: 200 },
		{ ...mockBoard, slug: 'board3', name: 'Board 3', member_count: 300 }
	];

	it('should render list of boards', () => {
		render(BoardList, { boards: mockBoards });
		expect(screen.getByText('Board 1')).toBeInTheDocument();
		expect(screen.getByText('Board 2')).toBeInTheDocument();
		expect(screen.getByText('Board 3')).toBeInTheDocument();
	});

	it('should display member counts', () => {
		render(BoardList, { boards: mockBoards });
		expect(screen.getByText(/100/)).toBeInTheDocument();
		expect(screen.getByText(/200/)).toBeInTheDocument();
		expect(screen.getByText(/300/)).toBeInTheDocument();
	});

	it('should handle empty boards array', () => {
		render(BoardList, { boards: [] });
		// Should render without errors
		expect(screen.getByRole('list') || screen.getByRole('listitem')).toBeDefined();
	});

	it('should render board links', () => {
		render(BoardList, { boards: mockBoards });
		const links = screen.getAllByRole('link');
		expect(links.length).toBeGreaterThan(0);
	});
});
