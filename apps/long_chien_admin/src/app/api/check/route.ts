import { runEngine } from '@/lib/engine';

export const dynamic = 'force-dynamic';

/** Issues if the posted files ({name: json}) replaced the saved ones. */
export async function POST(req: Request) {
  return runEngine('check', await req.json());
}
