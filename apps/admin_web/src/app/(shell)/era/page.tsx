import { Suspense } from 'react';

import { EraScreen } from '@/screens/era-editor';

// /era/?slug=<slug> — a query param, not a dynamic segment, so opening an era
// is a client-side navigation and the in-memory draft survives. Old
// /eras/<slug> links are redirected here by firebase.json.
export default function Page() {
  return (
    <Suspense>
      <EraScreen />
    </Suspense>
  );
}
