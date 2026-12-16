'use client';

import { useRouter } from 'next/navigation';
import { useEffect } from 'react';

/** Static export has no server redirect: send the browser to the heroes. */
export default function Home() {
  const router = useRouter();
  useEffect(() => router.replace('/heroes/'), [router]);
  return null;
}
