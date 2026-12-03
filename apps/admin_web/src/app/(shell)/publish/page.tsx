import { Suspense } from 'react';

import { PublishScreen } from '@/screens/publish';

export default function Page() {
  return (
    <Suspense>
      <PublishScreen />
    </Suspense>
  );
}
