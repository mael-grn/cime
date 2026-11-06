import type { Metadata } from 'next';
import { EstablishmentServerService } from '@/services/server/EstablishmentServerService';
import { WelcomeBanner } from '@/components/dashboard/WelcomeBanner';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = await EstablishmentServerService.getName();
  return {
    title: `Tableau de bord | ${schoolName}`,
  };
}

export default async function SecureDashboardPage() {
  const schoolName = await EstablishmentServerService.getName();

  return (
    <div className="w-full flex flex-col gap-8">
      <WelcomeBanner schoolName={schoolName} />
    </div>
  );
}
