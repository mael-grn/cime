import type { ReactNode } from 'react';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { getSchoolName } from '@/utils/env';
import { UserServerService } from '@/services/server/UserServerService';
import { AppShell } from '@/components/layout/AppShell';

export default async function SecureLayout({ children }: { children: ReactNode }) {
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

  // Nom de l'établissement provenant uniquement des variables d'environnement
  const schoolName = getSchoolName();

  return (
    <AppShell user={user.toDTO()} schoolName={schoolName}>
      {children}
    </AppShell>
  );
}
