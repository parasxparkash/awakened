// Utility functions

/**
 * Generate tripcode - legacy version using base64
 * @deprecated Use generateSecureTripcode from crypto.ts for secure tripcodes
 */
export function generateTripcode(input: string): string {
  return btoa(input).slice(0, 6);
}

/**
 * Format relative time from timestamp (compact: "5m", "2h", "3d")
 * Handles future dates (clock skew) by showing "now".
 */
export function formatTime(timestamp: string | Date | null): string {
  if (!timestamp) return 'now';
  const date = new Date(timestamp);
  const now = new Date();
  let diff = Math.floor((now.getTime() - date.getTime()) / 1000);
  diff = Math.max(0, diff); // future dates -> "now"
  if (diff < 60) return diff === 0 ? 'now' : `${diff}s`;
  if (diff < 3600) return `${Math.floor(diff / 60)}m`;
  if (diff < 86400) return `${Math.floor(diff / 3600)}h`;
  return `${Math.floor(diff / 86400)}d`;
}

/**
 * Format relative time with more detail (e.g., "5m 30s", "2h 15m", "3d 4h")
 * Handles future dates (clock skew) by showing "now".
 */
export function formatTimeDetailed(timestamp: string | Date | null): string {
  if (!timestamp) return 'now';
  const date = new Date(timestamp);
  const now = new Date();
  let diff = Math.floor((now.getTime() - date.getTime()) / 1000);
  diff = Math.max(0, diff); // future dates -> "now"

  if (diff < 60) return diff === 0 ? 'now' : `${diff}s`;
  if (diff < 3600) {
    const mins = Math.floor(diff / 60);
    const secs = diff % 60;
    return secs > 0 ? `${mins}m ${secs}s` : `${mins}m`;
  }
  if (diff < 86400) {
    const hrs = Math.floor(diff / 3600);
    const mins = Math.floor((diff % 3600) / 60);
    return mins > 0 ? `${hrs}h ${mins}m` : `${hrs}h`;
  }
  const days = Math.floor(diff / 86400);
  const hrs = Math.floor((diff % 86400) / 3600);
  return hrs > 0 ? `${days}d ${hrs}h` : `${days}d`;
}

/**
 * Format relative time for notifications (e.g., "just now", "5m ago", "2h ago")
 * Handles future dates (clock skew) by showing "just now".
 */
export function formatTimeAgo(timestamp: string | Date | null): string {
  if (!timestamp) return 'now';
  const date = new Date(timestamp);
  const now = new Date();
  let diff = Math.floor((now.getTime() - date.getTime()) / 1000);
  diff = Math.max(0, diff); // future dates -> "just now"
  if (diff < 60) return 'just now';
  if (diff < 3600) return `${Math.floor(diff / 60)}m ago`;
  if (diff < 86400) return `${Math.floor(diff / 3600)}h ago`;
  if (diff < 604800) return `${Math.floor(diff / 86400)}d ago`;
  return date.toLocaleDateString();
}

/**
 * Format member count with k suffix
 */
export function formatMemberCount(count: number | null): string {
  if (!count) return '0';
  if (count >= 1000) return (count / 1000).toFixed(1) + 'k';
  return count.toString();
}