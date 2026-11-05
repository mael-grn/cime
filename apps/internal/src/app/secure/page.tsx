import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';

export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Tableau de bord | ${schoolName}`,
  };
}

export default function SecureDashboardPage() {
  return (
    <div className="flex flex-col gap-6">
      <h1 className="font-titre text-section text-encre">Tableau de bord</h1>
    </div>
  );
}
