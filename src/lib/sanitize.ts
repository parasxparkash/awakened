/**
 * Security utilities for sanitizing user input and preventing XSS attacks
 */

/**
 * Sanitize text content by removing HTML tags and dangerous characters
 * This prevents XSS attacks when rendering user-generated content
 */
export function sanitizeText(text: string | null | undefined): string {
  if (!text) return '';
  
  // Create a temporary DOM element to escape HTML
  const div = document.createElement('div');
  div.textContent = String(text);
  const sanitized = div.textContent || div.innerText || '';
  
  // Additional safety: remove any remaining HTML-like patterns
  return sanitized
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#x27;')
    .replace(/\//g, '&#x2F;');
}

/**
 * Sanitize text for display (allows basic formatting but prevents scripts)
 * Use this when you need to preserve some formatting but prevent XSS
 */
export function sanitizeForDisplay(text: string | null | undefined): string {
  if (!text) return '';
  
  const str = String(text);
  
  // Remove script tags and event handlers
  return str
    .replace(/<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>/gi, '')
    .replace(/on\w+\s*=\s*["'][^"']*["']/gi, '')
    .replace(/javascript:/gi, '')
    .replace(/data:text\/html/gi, '');
}

/**
 * Validate and sanitize search query input
 */
export function sanitizeSearchQuery(query: string): string {
  if (!query) return '';
  
  // Trim and limit length
  let sanitized = query.trim().substring(0, 200);
  
  // Remove SQL injection patterns (basic protection)
  // Note: Database function should also sanitize, but defense in depth
  sanitized = sanitized
    .replace(/['";\\]/g, '') // Remove SQL metacharacters
    .replace(/--/g, '') // Remove SQL comments
    .replace(/\/\*/g, '') // Remove SQL block comments
    .replace(/\*\//g, '');
  
  return sanitized;
}

/**
 * Sanitize username input
 */
export function sanitizeUsername(username: string): string {
  if (!username) return '';
  
  // Only allow alphanumeric and underscore, convert to lowercase
  return username
    .toLowerCase()
    .replace(/[^a-z0-9_]/g, '')
    .substring(0, 20);
}
