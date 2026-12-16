import type { NextConfig } from 'next';

// Runs as a local server: the API routes call the battle_engine content CLI,
// which reads and writes content/long_chien in this checkout.
const config: NextConfig = {
  reactStrictMode: true,
  devIndicators: false,
};

export default config;
