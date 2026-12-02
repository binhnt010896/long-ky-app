import { Suspense } from 'react';

import { MediaScreen } from '@/screens/media';

export default function Page() {
  return (
    <Suspense>
      <MediaScreen />
    </Suspense>
  );
}
