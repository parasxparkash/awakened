// Cryptographic Utilities
// Uses Web Crypto API for secure hashing

/**
 * Generate a secure anon hash from input
 * This provides pseudonymity while maintaining uniqueness
 * Uses only the input (user ID) to ensure consistency - same user always gets same hash
 */
export async function generateAnonHash(input: string): Promise<string> {
  const encoder = new TextEncoder();
  // Only use input (user ID) to ensure deterministic hash per user
  const data = encoder.encode(input);
  const hash = await crypto.subtle.digest('SHA-256', data);
  
  return Array.from(new Uint8Array(hash), byte => 
    byte.toString(16).padStart(2, '0')
  ).join('').slice(0, 8);
}

/**
 * Generate a secure tripcode from input
 * More secure than base64 - uses SHA-256
 */
export async function generateSecureTripcode(input: string): Promise<string> {
  const encoder = new TextEncoder();
  const data = encoder.encode(input);
  const hash = await crypto.subtle.digest('SHA-256', data);
  
  // Convert to base64-like string and take first 8 chars
  const hashArray = Array.from(new Uint8Array(hash));
  const base64 = btoa(String.fromCharCode.apply(null, hashArray));
  return base64.replace(/[+/=]/g, '').slice(0, 8);
}
