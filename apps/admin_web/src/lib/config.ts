/** Public Firebase web config for project long-ky-app — the same values
 * apps/admin shipped in firebase_options.dart. Not secrets: every web
 * client receives them; access is enforced by the Worker. */
export const firebaseConfig = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY || 'AIzaSyDJU2jsFGOKnVyBRvmTXFc9atqQnhWCl18',
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN || 'long-ky-app.firebaseapp.com',
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID || 'long-ky-app',
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID || '1:240841070468:web:178cf934c969d76011efd1',
  messagingSenderId: process.env.NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID || '240841070468',
  storageBucket: process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET || 'long-ky-app.firebasestorage.app',
};

/** The one Worker this CMS ever talks to (services/cms_api). */
export const CMS_API_BASE_URL =
  process.env.NEXT_PUBLIC_CMS_API_BASE_URL || 'https://long-ky-cms-api.binhnt-010896.workers.dev';

/** Public CDN for converted media and narration. */
export const CDN_MEDIA_BASE = 'https://media.binh-nt.dev/media';
export const CDN_AUDIO_BASE = 'https://media.binh-nt.dev/audio/vi';
