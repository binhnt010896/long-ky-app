import { runEngine } from '@/lib/engine';

export const dynamic = 'force-dynamic';

/** Replaces one content file. 422 with the issues if it has errors. */
export async function PUT(req: Request, { params }: { params: Promise<{ name: string }> }) {
  const { name } = await params;
  return runEngine('save', { name, file: await req.json() });
}
