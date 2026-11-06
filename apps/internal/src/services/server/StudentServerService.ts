import { query, getDbPool } from '@/utils/db';
import { Student, type StudentDbRow, type GuardianRelationship } from '@/models/Student';

export interface CreateStudentInput {
  firstName: string;
  lastName: string;
  birthDate: string; // YYYY-MM-DD
  guardians: Array<{
    guardianId: string;
    relationship: GuardianRelationship;
    relationshipCustom?: string;
  }>;
}

export interface UpdateStudentInput {
  firstName?: string;
  lastName?: string;
  birthDate?: string; // YYYY-MM-DD
  guardians?: Array<{
    guardianId: string;
    relationship: GuardianRelationship;
    relationshipCustom?: string;
  }>;
}

const STUDENT_SELECT_SQL = `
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
`;

export class StudentServerService {
  /**
   * Vérifie si un élève existe par son identifiant.
   */
  public static async exists(id: string): Promise<boolean> {
    const result = await query<{ id: string }>(
      'SELECT id FROM students WHERE id = $1 LIMIT 1',
      [id]
    );
    return result.rows.length > 0;
  }

  /**
   * Récupère la liste complète des élèves et leurs responsables légaux depuis la base de données.
   */
  public static async getAll(): Promise<Student[]> {
    const sql = `
      ${STUDENT_SELECT_SQL}
      GROUP BY s.id
      ORDER BY s.last_name ASC, s.first_name ASC
    `;
    const result = await query<StudentDbRow>(sql);
    return result.rows.map((row) => Student.fromRow(row));
  }

  /**
   * Récupère un élève par son identifiant unique depuis la base de données.
   */
  public static async getById(id: string): Promise<Student | null> {
    const sql = `
      ${STUDENT_SELECT_SQL}
      WHERE s.id = $1
      GROUP BY s.id
      LIMIT 1
    `;
    const result = await query<StudentDbRow>(sql, [id]);
    const row = result.rows[0];
    return row ? Student.fromRow(row) : null;
  }

  /**
   * Crée un élève et ses liaisons de responsables en base dans une transaction.
   */
  public static async create(input: CreateStudentInput): Promise<Student> {
    const client = await getDbPool().connect();

    try {
      await client.query('BEGIN');

      const insertResult = await client.query<{ id: string }>(
        `INSERT INTO students (first_name, last_name, birth_date)
         VALUES ($1, $2, $3)
         RETURNING id`,
        [input.firstName.trim(), input.lastName.trim(), input.birthDate]
      );

      const studentId = insertResult.rows[0]?.id;
      if (!studentId) {
        throw new Error('Échec de la création de l’élève.');
      }

      for (let i = 0; i < input.guardians.length; i++) {
        const g = input.guardians[i]!;
        await client.query(
          `INSERT INTO student_guardians (student_id, guardian_id, relationship, relationship_custom, is_primary)
           VALUES ($1, $2, $3, $4, $5)`,
          [
            studentId,
            g.guardianId,
            g.relationship,
            g.relationship === 'AUTRE' ? g.relationshipCustom || null : null,
            i === 0,
          ]
        );
      }

      await client.query('COMMIT');

      const fetchSql = `
        ${STUDENT_SELECT_SQL}
        WHERE s.id = $1
        GROUP BY s.id
      `;
      const fetched = await query<StudentDbRow>(fetchSql, [studentId]);
      const createdRow = fetched.rows[0];
      if (!createdRow) {
        throw new Error('Impossible de charger l’élève nouvellement créé.');
      }

      return Student.fromRow(createdRow);
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  /**
   * Met à jour un élève et ses responsables en base dans une transaction.
   */
  public static async update(id: string, input: UpdateStudentInput): Promise<Student> {
    const client = await getDbPool().connect();

    try {
      await client.query('BEGIN');

      if (input.firstName !== undefined || input.lastName !== undefined || input.birthDate !== undefined) {
        await client.query(
          `UPDATE students 
           SET 
             first_name = COALESCE($1, first_name),
             last_name = COALESCE($2, last_name),
             birth_date = COALESCE($3, birth_date),
             updated_at = NOW()
           WHERE id = $4`,
          [
            input.firstName ? input.firstName.trim() : null,
            input.lastName ? input.lastName.trim() : null,
            input.birthDate || null,
            id,
          ]
        );
      }

      if (input.guardians !== undefined) {
        await client.query('DELETE FROM student_guardians WHERE student_id = $1', [id]);

        for (let i = 0; i < input.guardians.length; i++) {
          const g = input.guardians[i]!;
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

      const fetchSql = `
        ${STUDENT_SELECT_SQL}
        WHERE s.id = $1
        GROUP BY s.id
        LIMIT 1
      `;
      const updatedResult = await client.query<StudentDbRow>(fetchSql, [id]);
      const updatedRow = updatedResult.rows[0];
      if (!updatedRow) {
        throw new Error('Impossible de charger l’élève mis à jour.');
      }

      return Student.fromRow(updatedRow);
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }
}
