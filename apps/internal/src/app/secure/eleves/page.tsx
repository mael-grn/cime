import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';
import { StudentServerService } from '@/services/server/StudentServerService';
import type { StudentDTO } from '@/models/Student';
import { StudentListClient } from '@/components/students/StudentListClient';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Élèves | ${schoolName}`,
  };
}

export default async function ElevesPage() {
  let initialStudents: StudentDTO[] = [];
  try {
    const students = await StudentServerService.getAll();
    initialStudents = students.map((s) => s.toDTO());
  } catch (error) {
    console.error('Erreur chargement SSR élèves:', error);
  }

  return <StudentListClient initialStudents={initialStudents} />;
}
