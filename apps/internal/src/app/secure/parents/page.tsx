import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';

export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Parents | ${schoolName}`,
  };
}

export default function ParentsPage() {
  return (
    <div className="w-full flex flex-col gap-8" />
  );
}
