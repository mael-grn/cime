import { NextResponse } from 'next/server';
import { z } from 'zod';
import { query, getDbPool } from '@/utils/db';
import { Student, type StudentDbRow } from '@/models/Student';
import { verifyAuthSession } from '@/utils/serverAuth';

const createStudentSchema = z.object({
  firstName: z.string().min(1, 'Le prénom est obligatoire'),
  lastName: z.string().min(1, 'Le nom est obligatoire'),
  birthDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Format de date invalide (YYYY-MM-DD)'),
  guardians: z
    .array(
      z.object({
        guardianId: z.string().uuid('Identifiant de responsable invalide'),
        relationship: z.enum(['PERE', 'MERE', 'GRAND_PERE', 'GRAND_MERE', 'TUTEUR', 'AUTRE']),
        relationshipCustom: z.string().optional().nullable(),
      })
    )
    .min(1, 'Au moins un responsable légal est obligatoire'),
});

export async function GET() {
  try {
    const auth = await verifyAuthSession();
    if (!auth.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Non authentifié.' },
        { status: auth.status || 401 }
      );
    }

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

    const result = await query<StudentDbRow>(sql);
    const students = result.rows.map((row) => Student.fromRow(row).toDTO());

    return NextResponse.json({
      success: true,
      students,
    });
  } catch (error) {
    console.error('Erreur GET /api/students:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la récupération des élèves.' },
      { status: 500 }
    );
  }
}

export async function POST(request: Request) {
  try {
    const auth = await verifyAuthSession();
    if (!auth.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Non authentifié.' },
        { status: auth.status || 401 }
      );
    }

    const body = await request.json();
    const parsed = createStudentSchema.safeParse(body);

    if (!parsed.success) {
      return NextResponse.json(
        { success: false, error: parsed.error.issues[0]?.message || 'Données invalides.' },
        { status: 400 }
      );
    }

    const { firstName, lastName, birthDate, guardians } = parsed.data;

    // Validation date
    const dateObj = new Date(birthDate);
    if (isNaN(dateObj.getTime()) || dateObj > new Date()) {
      return NextResponse.json(
        { success: false, error: 'La date de naissance ne peut pas être dans le futur.' },
        { status: 400 }
      );
    }

    // Transaction PostgreSQL pour insérer l'élève et ses liaisons responsables
    const client = await getDbPool().connect();
    try {
      await client.query('BEGIN');

      const studentInsertResult = await client.query<{ id: string }>(
        `INSERT INTO students (first_name, last_name, birth_date)
         VALUES ($1, $2, $3)
         RETURNING id`,
        [firstName.trim(), lastName.trim(), birthDate]
      );

      const studentId = studentInsertResult.rows[0]?.id;
      if (!studentId) {
        throw new Error('Échec de la création de l’élève.');
      }

      for (let i = 0; i < guardians.length; i++) {
        const g = guardians[i]!;
        await client.query(
          `INSERT INTO student_guardians (student_id, guardian_id, relationship, relationship_custom, is_primary)
           VALUES ($1, $2, $3, $4, $5)`,
          [
            studentId,
            g.guardianId,
            g.relationship,
            g.relationship === 'AUTRE' ? g.relationshipCustom || null : null,
            i === 0, // le premier responsable est marqué comme contact principal
          ]
        );
      }

      await client.query('COMMIT');

      // Récupération complète de l'élève créé
      const fetchSql = `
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
        WHERE s.id = $1
        GROUP BY s.id
      `;

      const fetched = await query<StudentDbRow>(fetchSql, [studentId]);
      const createdRow = fetched.rows[0];

      if (!createdRow) {
        throw new Error('Impossible de charger l’élève nouvellement créé.');
      }

      const createdStudent = Student.fromRow(createdRow);

      return NextResponse.json(
        {
          success: true,
          student: createdStudent.toDTO(),
        },
        { status: 201 }
      );
    } catch (txError) {
      await client.query('ROLLBACK');
      throw txError;
    } finally {
      client.release();
    }
  } catch (error) {
    console.error('Erreur POST /api/students:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la création de l’élève.' },
      { status: 500 }
    );
  }
}
