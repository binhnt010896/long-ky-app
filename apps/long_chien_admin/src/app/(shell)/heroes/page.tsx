'use client';

import { CollectionPage } from '@/components/collection-page';
import { heroes } from '@/lib/schema';

export default function Page() {
  return <CollectionPage col={heroes} />;
}
