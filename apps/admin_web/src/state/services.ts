import { CmsApiClient } from '@/lib/api/cms-api-client';
import { currentIdToken } from '@/lib/auth/auth-service';
import { CMS_API_BASE_URL } from '@/lib/config';
import { DEMO, demoFetch } from '@/lib/demo';

let api: CmsApiClient | null = null;

export function getApi(): CmsApiClient {
  api ??= new CmsApiClient({ baseUrl: DEMO ? 'https://demo.local' : CMS_API_BASE_URL, idToken: currentIdToken, fetch: DEMO ? demoFetch : undefined });
  return api;
}

/** Tests inject a client bound to MSW or a fake fetch. */
export function setApi(client: CmsApiClient | null): void {
  api = client;
}
