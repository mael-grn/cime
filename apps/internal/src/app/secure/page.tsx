import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';
import { WelcomeBanner } from '@/components/dashboard/WelcomeBanner';
import {SESSION_COOKIE_NAME, verifySessionToken} from "@/utils/auth";
import {redirect} from "next/navigation";
import {UserServerService} from "@/services/server/UserServerService";
import {cookies} from "next/headers";

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Tableau de bord | ${schoolName}`,
  };
}

export default async function SecureDashboardPage() {
  const schoolName = getSchoolName();
  const cookieStore = await cookies();
  const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

  if (!token) {
    redirect('/login');
  }
  const session = await verifySessionToken(token);
  if (!session) {
    redirect('/login');
  }

  // Récupération de l'utilisateur actif via le service serveur
  const user = await UserServerService.findById(session.sub);
  if (!user || !user.isActive) {
    redirect('/login');
  }

  return (
    <div className="w-full flex flex-col gap-8">
      <h1 className={"font-titre text-affiche text-sur-accent font-black"}>Bonjour, {user.firstName}</h1>
      <WelcomeBanner schoolName={schoolName} />
    </div>
  );
}
