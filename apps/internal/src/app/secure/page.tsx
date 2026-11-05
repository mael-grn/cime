import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';
import { WelcomeBanner } from '@/components/dashboard/WelcomeBanner';

export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Tableau de bord | ${schoolName}`,
  };
}

export default function SecureDashboardPage() {
  const schoolName = getSchoolName();

  return (
    <div className="w-full flex flex-col gap-8">
      <WelcomeBanner schoolName={schoolName} />
    </div>
  );
}
