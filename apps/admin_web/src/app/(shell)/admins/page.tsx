import { Suspense } from 'react';

import { AdminsScreen } from '@/screens/admins';

export default function Page() {
  return (
    <Suspense>
      <AdminsScreen />
    </Suspense>
  );
}
