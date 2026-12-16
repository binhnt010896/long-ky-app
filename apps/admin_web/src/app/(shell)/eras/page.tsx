import { Suspense } from 'react';

import { ContentScreen } from '@/screens/content';

export default function Page() {
  return (
    <Suspense>
      <ContentScreen />
    </Suspense>
  );
}
