/** Public Firebase web config for project long-ky-app, the same values the
 * Long Ký CMS ships. Not secrets: every web client receives them; access is
 * enforced by services/cms_api. */
export const firebaseConfig = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY || 'AIzaSyDJU2jsFGOKnVyBRvmTXFc9atqQnhWCl18',
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN || 'long-ky-app.firebaseapp.com',
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID || 'long-ky-app',
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID || '1:240841070468:web:178cf934c969d76011efd1',
};

/** The Worker that holds the GitHub token (services/cms_api). */
export const CMS_API_BASE_URL = process.env.NEXT_PUBLIC_CMS_API_BASE_URL || 'https://long-ky-cms-api.binhnt-010896.workers.dev';

/** Where the game's content lives in the repo. */
export const CONTENT_DIR = 'content/long_chien';
export const CONTENT_FILES = ['heroes', 'enemies', 'gear', 'stages', 'game'] as const;
