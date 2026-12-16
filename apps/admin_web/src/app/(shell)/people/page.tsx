import { Suspense } from 'react';

import { PeopleScreen } from '@/screens/people';

export default function Page() {
  return (
    <Suspense>
      <PeopleScreen />
    </Suspense>
  );
}
