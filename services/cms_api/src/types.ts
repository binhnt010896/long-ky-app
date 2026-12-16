/** Everything the Worker reads from its wrangler.toml bindings/vars plus the
 * secrets set via `wrangler secret put` (`GITHUB_TOKEN`, `FIREBASE_SA_KEY`). */
export interface Env {
  SOURCES_BUCKET: R2Bucket;
  /** Password-admin accounts the superadmin created (`admin:<email>` → AdminRecord JSON). */
  ADMINS: KVNamespace;
  FIREBASE_PROJECT_ID: string;
  GITHUB_OWNER: string;
  GITHUB_REPO: string;
  GITHUB_TOKEN: string;
  /** Comma-separated Google accounts with full rights, including managing admins. */
  SUPERADMIN_EMAILS: string;
  /** Pre-roles name for SUPERADMIN_EMAILS; still honoured if set. */
  ALLOWED_EMAILS?: string;
  /** Service-account JSON for the Identity Toolkit admin API (create /
   * re-password / delete password admins). Only the /admins routes need it. */
  FIREBASE_SA_KEY?: string;
  /** Comma-separated origins of the deployed admins allowed by CORS. */
  CMS_ORIGIN: string;
}
