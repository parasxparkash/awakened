import adapter from '@sveltejs/adapter-netlify';

/** @type {import('@sveltejs/kit').Config} */
const config = {
	kit: {
		// Netlify adapter for serverless functions support
		adapter: adapter(),
		alias: {
			$components: 'src/components'
		}
	}
};

export default config;
