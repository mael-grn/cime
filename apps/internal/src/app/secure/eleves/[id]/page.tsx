import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { getSchoolName } from '@/utils/env';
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

  return <StudentDetailClient initialStudent={student.toDTO()} />;
}
