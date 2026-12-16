import { runEngine } from '@/lib/engine';

export const dynamic = 'force-dynamic';

/** Auto battles on a stage: {stage, runs?, gearLevel?, files?}. */
export async function POST(req: Request) {
  return runEngine('simulate', await req.json());
}
