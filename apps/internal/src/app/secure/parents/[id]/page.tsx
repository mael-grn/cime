import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { cookies } from 'next/headers';
import { getSchoolName } from '@/utils/env';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { UserServerService } from '@/services/server/UserServerService';
import { GuardianServerService } from '@/services/server/GuardianServerService';
import { GuardianDetailClient } from '@/components/guardians/GuardianDetailClient';

interface GuardianDetailPageProps {
  params: Promise<{ id: string }>;
}

export async function generateMetadata({ params }: GuardianDetailPageProps): Promise<Metadata> {
  const { id } = await params;
  const guardian = await GuardianServerService.getById(id);
  const schoolName = getSchoolName();

  if (!guardian) {
    return {
      title: `Responsable introuvable | ${schoolName}`,
    };
  }

  return {
    title: `${guardian.fullName} | ${schoolName}`,
  };
}

export default async function GuardianDetailPage({ params }: GuardianDetailPageProps) {
  const { id } = await params;
  const guardian = await GuardianServerService.getById(id);

  if (!guardian) {
    notFound();
  }

  const students = await GuardianServerService.getStudentsForGuardian(id);

  // Vérification de la session et des droits administrateur côté serveur
  const cookieStore = await cookies();
  const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;
  let canEdit = false;

  if (token) {
    const session = await verifySessionToken(token);
    if (session) {
      if (session.isAdmin) {
        canEdit = true;
      } else {
        const user = await UserServerService.findById(session.sub);
        if (user && user.isActive && user.isAdmin) {
          canEdit = true;
        }
      }
    }
  }

  const guardianData = {
    ...guardian.toDTO(),
    students,
  };

  return (
    <GuardianDetailClient
      initialGuardian={guardianData}
      canEdit={canEdit}
    />
  );
}
