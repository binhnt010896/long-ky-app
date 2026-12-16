import { createRemoteJWKSet, jwtVerify } from 'jose';

import { getAdminRecord, superadminEmails } from './admins';
import type { Env } from './types';

export class AuthError extends Error {
  status: number;
  constructor(message: string, status = 401) {
    super(message);
    this.status = status;
  }
}

/** The claims this Worker cares about from a Firebase ID token. */
export interface IdTokenClaims {
  email?: string;
  email_verified?: boolean;
  /** Firebase uid. */
  sub?: string;
  /** When the user actually signed in (seconds) — not when this token was minted. */
  auth_time?: number;
  firebase?: { sign_in_provider?: string };
}

export type Role = 'superadmin' | 'admin';

export interface CmsUser {
  email: string;
  uid: string;
  role: Role;
}

/** Verifies a Firebase ID token's signature/issuer/audience. Injectable so
 * tests don't need Google's JWKS endpoint. */
export type IdTokenVerifier = (token: string, projectId: string) => Promise<IdTokenClaims>;

const GOOGLE_SECURETOKEN_JWKS = createRemoteJWKSet(
  new URL('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'),
);

export const verifyFirebaseIdToken: IdTokenVerifier = async (token, projectId) => {
  const { payload } = await jwtVerify(token, GOOGLE_SECURETOKEN_JWKS, {
    issuer: `https://securetoken.google.com/${projectId}`,
    audience: projectId,
  });
  return payload as IdTokenClaims;
};

export { superadminEmails };

/**
 * Verifies `Authorization: Bearer <Firebase ID token>` and decides the role:
 *
 * - **superadmin** — signed in with Google, verified email listed in
 *   SUPERADMIN_EMAILS.
 * - **admin** — signed in with email + password, and the superadmin created
 *   this exact account: the KV record for the email names the token's uid,
 *   and the sign-in happened after the account was bound (or last
 *   re-passworded), so sessions from before a password reset stop working.
 *
 * Throws AuthError: 401 "not a valid caller", 403 "valid caller, not allowed".
 */
export async function requireUser(
  request: Request,
  env: Env,
  verify: IdTokenVerifier = verifyFirebaseIdToken,
): Promise<CmsUser> {
  const header = request.headers.get('Authorization');
  if (!header || !header.startsWith('Bearer ')) throw new AuthError('Missing bearer token');
  const token = header.slice('Bearer '.length).trim();
  if (!token) throw new AuthError('Missing bearer token');

  let claims: IdTokenClaims;
  try {
    claims = await verify(token, env.FIREBASE_PROJECT_ID);
  } catch {
    // One message for malformed / wrong project / expired / foreign signer.
    throw new AuthError('Invalid or expired token');
  }

  const email = claims.email?.toLowerCase();
  const provider = claims.firebase?.sign_in_provider;
  if (!email || !claims.sub) throw new AuthError('Token has no verified email');

  if (provider === 'password') {
    const record = await getAdminRecord(env, email);
    const signedInAt = claims.auth_time ?? 0;
    if (!record || record.uid !== claims.sub || signedInAt < record.boundAt) {
      throw new AuthError(`${claims.email} is not allowed to use the CMS`, 403);
    }
    return { email: claims.email!, uid: claims.sub, role: 'admin' };
  }

  // Everything else must be the Google superadmin path.
  if (claims.email_verified !== true) throw new AuthError('Token has no verified email');
  if (provider !== undefined && provider !== 'google.com') {
    throw new AuthError(`${claims.email} must sign in with Google`, 403);
  }
  if (!superadminEmails(env).includes(email)) {
    throw new AuthError(`${claims.email} is not allowed to use the CMS`, 403);
  }
  return { email: claims.email!, uid: claims.sub, role: 'superadmin' };
}
