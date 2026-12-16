import { runEngine } from '@/lib/engine';

export const dynamic = 'force-dynamic';

/** Every content file, its issues and the option lists. */
export async function GET() {
  return runEngine('load');
}
