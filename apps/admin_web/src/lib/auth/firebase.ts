import { getApps, initializeApp, type FirebaseApp } from 'firebase/app';
import { browserLocalPersistence, getAuth, setPersistence, type Auth } from 'firebase/auth';

import { firebaseConfig } from '../config';

let app: FirebaseApp | null = null;
let auth: Auth | null = null;

/** Lazily initialised so nothing touches Firebase during the static build. */
export function firebaseAuth(): Auth {
  if (!auth) {
    app = getApps()[0] ?? initializeApp(firebaseConfig);
    auth = getAuth(app);
    void setPersistence(auth, browserLocalPersistence);
  }
  return auth;
}
