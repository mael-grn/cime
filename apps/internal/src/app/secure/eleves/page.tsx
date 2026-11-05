import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';

export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Élèves | ${schoolName}`,
  };
}

export default function ElevesPage() {
  return (
    <div className="w-full flex flex-col gap-8" />
  );
}
