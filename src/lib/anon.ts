import { get } from 'svelte/store';
import { currentUser } from './auth';

/**
 * Get anon hash - prefers authenticated user's hash, falls back to legacy localStorage
 * @deprecated Use currentUser.anon_hash from auth store instead for authenticated users
 */
export function getAnonHash(): string {
  // If user is authenticated, use their anon_hash
  const user = get(currentUser);
  if (user?.anon_hash) {
    return user.anon_hash;
  }
  
  // Legacy fallback for unauthenticated scenarios
  let hash = localStorage.getItem('anon_hash');
  if (!hash) {
    hash = crypto.randomUUID().slice(0, 8);
    localStorage.setItem('anon_hash', hash);
  }
  return hash;
}