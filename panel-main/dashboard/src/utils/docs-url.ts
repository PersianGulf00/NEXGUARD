import { DOCUMENTATION } from '@/constants/Project'

/**
 * Generates a documentation URL for a given page path
 * Format: docs.nexguard.org/{locale}/panel/{page}
 * Special case: /nodes routes use docs.nexguard.org/{locale}/node/
 *
 * @param pagePath - The page path (e.g., '/settings', '/users', '/nodes/cores')
 * @returns The full documentation URL
 */
export function getDocsUrl(_pagePath: string): string {
  // NEXGUARD keeps every in-app help link local: the built-in API explorer.
  return DOCUMENTATION
}
