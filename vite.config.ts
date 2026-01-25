import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

/** Workaround for vite-plugin-svelte hot-update calling Object.values(server.environments)
 * when Vitest's Vite server doesn't provide it. Only applied in test mode. */
function vitestEnvironmentsShim() {
	return {
		name: 'vitest-environments-shim',
		enforce: 'pre' as const,
		configureServer(server: { environments?: Record<string, unknown> }) {
			if (server.environments == null) {
				server.environments = {};
			}
		}
	};
}

export default defineConfig(({ mode }) => {
	const isTest = mode === 'test';

	return {
		plugins: [...(isTest ? [vitestEnvironmentsShim()] : []), sveltekit()],
		build: {
			// Optimize chunk sizes
			chunkSizeWarningLimit: 1000,
			rollupOptions: {
				output: {
					// Manual chunk splitting for better caching
					manualChunks(id) {
						// Handle vendor chunks (excluding supabase which may be externalized)
						if (id.includes('node_modules') && !id.includes('@supabase/supabase-js')) {
							return 'vendor';
						}
						// Component chunks (large components)
						if (id.includes('/src/components/PostList.svelte')) {
							return 'components';
						}
						if (id.includes('/src/components/PostComposer.svelte')) {
							return 'components';
						}
						if (id.includes('/src/components/ThreadList.svelte')) {
							return 'components';
						}
					}
				}
			}
		},
		// Optimize dependencies
		optimizeDeps: {
			include: ['@supabase/supabase-js']
		},
		// Performance optimizations
		server: {
			// Enable HTTP/2 for better performance (skip in test mode)
			...(isTest ? {} : { http2: true })
		},
		// Vitest configuration
		test: {
			include: ['test/**/*.{test,spec}.{js,ts}'],
			environment: 'jsdom',
			setupFiles: ['./test/setup.ts'],
			globals: true,
			coverage: {
				provider: 'v8',
				reporter: ['text', 'json', 'html', 'lcov'],
				exclude: [
					'node_modules/',
					'test/',
					'**/*.d.ts',
					'**/*.config.{js,ts}',
					'**/dist/',
					'**/build/',
					'**/.svelte-kit/'
				],
				include: ['src/**/*.{js,ts,svelte}']
			},
			testTimeout: 10000,
			hookTimeout: 10000,
			// Resolve aliases for tests
			resolve: {
				alias: {
					$lib: '/src/lib',
					$components: '/src/components',
					$routes: '/src/routes'
				}
			}
		}
	};
});
