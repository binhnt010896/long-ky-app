import type { NextConfig } from 'next';

// Static export: every call goes browser → services/cms_api with a Firebase
// ID token, so there is nothing to render on a server. Keeps Firebase
// Hosting on long-ky-admin.web.app — the Worker's CORS origin — unchanged.
if (process.env.NODE_ENV === 'production' && process.env.NEXT_PUBLIC_CMS_DEMO === '1') {
  throw new Error('Refusing to build with NEXT_PUBLIC_CMS_DEMO=1 — demo mode is for `npm run demo` only.');
}

const config: NextConfig = {
  output: 'export',
  trailingSlash: true,
  images: { unoptimized: true },
  reactStrictMode: true,
};

export default config;
