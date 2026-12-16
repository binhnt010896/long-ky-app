'use client';

import { CollectionPage } from '@/components/collection-page';
import { gear } from '@/lib/schema';

export default function Page() {
  return <CollectionPage col={gear} />;
}
