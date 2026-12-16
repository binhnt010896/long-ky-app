'use client';

import { CollectionPage } from '@/components/collection-page';
import { stages } from '@/lib/schema';

export default function Page() {
  return <CollectionPage col={stages} />;
}
