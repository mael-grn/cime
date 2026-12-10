import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { cookies } from 'next/headers';
import { getSchoolName } from '@/utils/env';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { UserServerService } from '@/services/server/UserServerService';
import { StudentServerService } from '@/services/server/StudentServerService';
import { StudentDetailClient } from '@/components/students/StudentDetailClient';

interface StudentDetailPageProps {
  params: Promise<{ id: string }>;
}

export async function generateMetadata({ params }: StudentDetailPageProps): Promise<Metadata> {
  const { id } = await params;
  const student = await StudentServerService.getById(id);
  const schoolName = getSchoolName();

  if (!student) {
    return {
      title: `Élève introuvable | ${schoolName}`,
    };
  }

  return {
    title: `${student.fullName} | ${schoolName}`,
  };
}

export default async function StudentDetailPage({ params }: StudentDetailPageProps) {
  const { id } = await params;
  const student = await StudentServerService.getById(id);

  if (!student) {
    notFound();
  }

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

  return (
    <StudentDetailClient
      initialStudent={student.toDTO()}
      canEdit={canEdit}
    />
  );
}
