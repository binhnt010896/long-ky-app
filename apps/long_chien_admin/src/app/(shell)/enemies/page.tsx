'use client';

import { CollectionPage } from '@/components/collection-page';
import { enemies } from '@/lib/schema';

export default function Page() {
  return <CollectionPage col={enemies} />;
}
