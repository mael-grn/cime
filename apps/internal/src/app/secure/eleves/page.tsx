import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';
import { query } from '@/utils/db';
import { Student, type StudentDbRow, type StudentDTO } from '@/models/Student';
import { StudentListClient } from '@/components/students/StudentListClient';

export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Élèves | ${schoolName}`,
  };
}

export default async function ElevesPage() {
  const sql = `
    SELECT 
      s.id, 
      s.first_name, 
      s.last_name, 
      s.birth_date, 
      s.created_at, 
      s.updated_at,
      COALESCE(
        json_agg(
          json_build_object(
            'guardian_id', g.id,
            'first_name', g.first_name,
            'last_name', g.last_name,
            'email', g.email,
            'phone', g.phone,
            'relationship', sg.relationship,
            'relationship_custom', sg.relationship_custom,
            'is_primary', sg.is_primary,
            'created_at', g.created_at
          )
        ) FILTER (WHERE g.id IS NOT NULL),
        '[]'::json
      ) AS guardians_json
    FROM students s
    LEFT JOIN student_guardians sg ON s.id = sg.student_id
    LEFT JOIN guardians g ON sg.guardian_id = g.id
    GROUP BY s.id
    ORDER BY s.last_name ASC, s.first_name ASC
  `;

  let initialStudents: StudentDTO[] = [];
  try {
    const result = await query<StudentDbRow>(sql);
    initialStudents = result.rows.map((row) => Student.fromRow(row).toDTO());
  } catch (error) {
    console.error('Erreur chargement SSR élèves:', error);
  }

  return <StudentListClient initialStudents={initialStudents} />;
}
