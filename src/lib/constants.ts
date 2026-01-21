// Application constants and default data

// Tag colors for visual variety in UI - pale yellow highlighter style
export const TAG_COLORS = [
  '#fff59d', // pale yellow
  '#ffe082', // light amber
  '#ffcc80', // pale orange
  '#a5d6a7', // pale green
  '#90caf9', // pale blue
  '#ce93d8', // pale purple
  '#f48fb1', // pale pink
  '#80deea', // pale cyan
];

// Get tag color by index (cycles through colors)
export const getTagColor = (index: number): string => TAG_COLORS[index % TAG_COLORS.length];

// Default communities shown when database returns empty
export const DEFAULT_COMMUNITIES = [
  { slug: 'awakening', description: 'Spiritual awakening journeys', member_count: 1247 },
  { slug: 'meditation', description: 'Mindfulness & meditation', member_count: 892 },
  { slug: 'consciousness', description: 'Expanding awareness', member_count: 756 },
  { slug: 'energy', description: 'Energy work & healing', member_count: 634 },
  { slug: 'dreams', description: 'Dream interpretation', member_count: 521 },
  { slug: 'cosmos', description: 'Cosmic connections', member_count: 489 },
  { slug: 'lightworkers', description: 'Lightworker community', member_count: 423 },
  { slug: 'channeling', description: 'Channeling & messages', member_count: 387 },
  { slug: 'ascension', description: 'Ascension journey', member_count: 356 },
  { slug: 'crystals', description: 'Crystal healing & energy', member_count: 312 },
];

// Default trending tags shown when database returns empty
export const DEFAULT_TAGS = [
  { name: 'awakening', usage_count: 342 },
  { name: 'meditation', usage_count: 287 },
  { name: 'energy', usage_count: 231 },
  { name: 'lightworker', usage_count: 198 },
  { name: 'consciousness', usage_count: 176 },
  { name: 'starseed', usage_count: 154 },
  { name: 'ascension', usage_count: 132 },
  { name: 'healing', usage_count: 121 },
];

// Pagination defaults
export const POSTS_PER_PAGE = 20;

// Post limits
export const POST_LIMIT = 5; // Daily post limit per user

// LocalStorage keys
export const STORAGE_KEYS = {
  THEME: 'awakend-theme',
  VISITOR_COUNT: 'awakend-visitor-count',
  LAST_VISIT: 'awakend-last-visit',
  PRESENCE_ID: 'awakend-presence-id',
} as const;

// Base visitor count for demo purposes
export const BASE_VISITOR_COUNT = 12847;
