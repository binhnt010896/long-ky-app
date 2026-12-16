import { Suspense } from 'react';

import { EventsScreen } from '@/screens/events';

export default function Page() {
  return (
    <Suspense>
      <EventsScreen />
    </Suspense>
  );
}
