import type { Metadata } from 'next';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { getSchoolName } from '@/utils/env';
import { UserServerService } from '@/services/server/UserServerService';
import { EstablishmentServerService } from '@/services/server/EstablishmentServerService';
import type { UserDTO } from '@/models/User';
import { SettingsContainer } from '@/components/settings/SettingsContainer';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Paramètres | ${schoolName}`,
  };
}

export default async function SettingsPage() {
  const cookieStore = await cookies();
  const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

  if (!token) {
    redirect('/login');
  }

  const session = await verifySessionToken(token);
  if (!session) {
    redirect('/login');
  }

  // Utilisateur connecté via le service serveur
  const currentUser = await UserServerService.findById(session.sub);
  if (!currentUser || !currentUser.isActive) {
    redirect('/login');
  }

  const currentUserDto = currentUser.toDTO();

  // Nom de l'établissement via le service serveur
  const schoolName = await EstablishmentServerService.getName();

  // Liste des membres de l'établissement (réservée exclusivement aux administrateurs)
  let members: UserDTO[] = [];
  if (currentUserDto.isAdmin) {
    const activeMembers = await UserServerService.findAllActive();
    members = activeMembers.map((member) => member.toDTO());
  }

  return (
    <SettingsContainer
      initialSchoolName={schoolName}
      initialMembers={members}
      currentUser={currentUserDto}
    />
  );
}
