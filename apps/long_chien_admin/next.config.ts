import type { NextConfig } from 'next';

// Static export for Firebase Hosting (site long-chien-admin). There is no
// server: the content rules run in the browser (public/engine, the
// battle_engine compiled to JS), and reading and saving go through
// services/cms_api with the signed-in admin's Firebase ID token.
const config: NextConfig = {
  output: 'export',
  trailingSlash: true,
  images: { unoptimized: true },
  reactStrictMode: true,
  devIndicators: false,
};

export default config;
