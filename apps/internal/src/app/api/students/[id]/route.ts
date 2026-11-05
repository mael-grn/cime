import { NextResponse } from 'next/server';
import { z } from 'zod';
import { query, getDbPool } from '@/utils/db';
import { Student, type StudentDbRow } from '@/models/Student';
import { verifyAuthSession } from '@/utils/serverAuth';

const updateStudentSchema = z.object({
  firstName: z.string().min(1, 'Le prénom est obligatoire').optional(),
  lastName: z.string().min(1, 'Le nom est obligatoire').optional(),
  birthDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Format de date invalide (YYYY-MM-DD)').optional(),
  guardians: z
    .array(
      z.object({
        guardianId: z.string().uuid('Identifiant de responsable invalide'),
        relationship: z.enum(['PERE', 'MERE', 'GRAND_PERE', 'GRAND_MERE', 'TUTEUR', 'AUTRE']),
        relationshipCustom: z.string().optional().nullable(),
      })
    )
    .min(1, 'Au moins un responsable légal est obligatoire')
    .optional(),
});

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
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
      WHERE s.id = $1
      GROUP BY s.id
      LIMIT 1
    `;

    const result = await query<StudentDbRow>(sql, [id]);
    const row = result.rows[0];

    if (!row) {
      return NextResponse.json(
        { success: false, error: 'Élève introuvable.' },
        { status: 404 }
      );
    }

    const student = Student.fromRow(row);
    return NextResponse.json({
      success: true,
      student: student.toDTO(),
    });
  } catch (error) {
    console.error('Erreur GET /api/students/[id]:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la récupération de l’élève.' },
      { status: 500 }
    );
  }
}

export async function PATCH(
  request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
    const auth = await verifyAuthSession();
    if (!auth.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Non authentifié.' },
        { status: auth.status || 401 }
      );
    }

    const body = await request.json();
    const parsed = updateStudentSchema.safeParse(body);

    if (!parsed.success) {
      return NextResponse.json(
        { success: false, error: parsed.error.issues[0]?.message || 'Données invalides.' },
        { status: 400 }
      );
    }

    const { firstName, lastName, birthDate, guardians } = parsed.data;

    if (birthDate) {
      const dateObj = new Date(birthDate);
      if (isNaN(dateObj.getTime()) || dateObj > new Date()) {
        return NextResponse.json(
          { success: false, error: 'La date de naissance ne peut pas être dans le futur.' },
          { status: 400 }
        );
      }
    }

    // Vérifier l'existence de l'élève
    const existingResult = await query<{ id: string }>(
      'SELECT id FROM students WHERE id = $1 LIMIT 1',
      [id]
    );

    if (existingResult.rows.length === 0) {
      return NextResponse.json(
        { success: false, error: 'Élève introuvable.' },
        { status: 404 }
      );
    }

    const client = await getDbPool().connect();
    try {
      await client.query('BEGIN');

      // Mise à jour de l'élève si champs fournis
      if (firstName !== undefined || lastName !== undefined || birthDate !== undefined) {
        await client.query(
          `UPDATE students 
           SET 
             first_name = COALESCE($1, first_name),
             last_name = COALESCE($2, last_name),
             birth_date = COALESCE($3, birth_date),
             updated_at = NOW()
           WHERE id = $4`,
          [
            firstName ? firstName.trim() : null,
            lastName ? lastName.trim() : null,
            birthDate || null,
            id,
          ]
        );
      }

      // Mise à jour des responsables légaux rattachés si fournis
      if (guardians !== undefined) {
        await client.query('DELETE FROM student_guardians WHERE student_id = $1', [id]);

        for (let i = 0; i < guardians.length; i++) {
          const g = guardians[i]!;
          await client.query(
            `INSERT INTO student_guardians (student_id, guardian_id, relationship, relationship_custom, is_primary)
             VALUES ($1, $2, $3, $4, $5)`,
            [
              id,
              g.guardianId,
              g.relationship,
              g.relationship === 'AUTRE' ? g.relationshipCustom || null : null,
              i === 0,
            ]
          );
        }
      }

      await client.query('COMMIT');

      // Récupérer l'élève mis à jour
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
        LIMIT 1
      `;

      const updatedResult = await client.query<StudentDbRow>(fetchSql, [id]);
      const updatedRow = updatedResult.rows[0];

      if (!updatedRow) {
        throw new Error('Impossible de charger l’élève mis à jour.');
      }

      const updatedStudent = Student.fromRow(updatedRow);

      return NextResponse.json({
        success: true,
        student: updatedStudent.toDTO(),
      });
    } catch (txError) {
      await client.query('ROLLBACK');
      throw txError;
    } finally {
      client.release();
    }
  } catch (error) {
    console.error('Erreur PATCH /api/students/[id]:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la mise à jour de l’élève.' },
      { status: 500 }
    );
  }
}
