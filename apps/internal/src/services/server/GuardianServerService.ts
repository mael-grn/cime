import { query } from '@/utils/db';
import { Guardian, type GuardianDbRow } from '@/models/Guardian';

export interface CreateGuardianInput {
  firstName: string;
  lastName: string;
  email: string;
  phone?: string | null;
}

export interface UpdateGuardianInput {
  firstName?: string;
  lastName?: string;
  email?: string;
  phone?: string | null;
}

export interface GuardianStudentLink {
  studentId: string;
  firstName: string;
  lastName: string;
  fullName: string;
  birthDate: string;
  relationship: string;
  relationshipCustom?: string | null;
  isPrimary: boolean;
}

export class GuardianServerService {
  /**
   * Récupère la liste de tous les responsables légaux enregistrés en base.
   */
  public static async getAll(): Promise<Guardian[]> {
    const result = await query<GuardianDbRow>(
      'SELECT id, first_name, last_name, email, phone, created_at, updated_at FROM guardians ORDER BY last_name ASC, first_name ASC'
    );
    return result.rows.map((row) => Guardian.fromRow(row));
  }

  /**
   * Récupère un responsable légal par son identifiant unique.
   */
  public static async getById(id: string): Promise<Guardian | null> {
    const result = await query<GuardianDbRow>(
      'SELECT id, first_name, last_name, email, phone, created_at, updated_at FROM guardians WHERE id = $1 LIMIT 1',
      [id]
    );
    const row = result.rows[0];
    return row ? Guardian.fromRow(row) : null;
  }

  /**
   * Récupère les élèves rattachés à un responsable légal.
   */
  public static async getStudentsForGuardian(guardianId: string): Promise<GuardianStudentLink[]> {
    const sql = `
      SELECT 
        s.id AS student_id,
        s.first_name,
        s.last_name,
        TO_CHAR(s.birth_date, 'YYYY-MM-DD') AS birth_date,
        sg.relationship,
        sg.relationship_custom,
        sg.is_primary
      FROM student_guardians sg
      JOIN students s ON sg.student_id = s.id
      WHERE sg.guardian_id = $1
      ORDER BY s.last_name ASC, s.first_name ASC
    `;
    const result = await query<{
      student_id: string;
      first_name: string;
      last_name: string;
      birth_date: string;
      relationship: string;
      relationship_custom: string | null;
      is_primary: boolean;
    }>(sql, [guardianId]);

    return result.rows.map((row) => ({
      studentId: row.student_id,
      firstName: row.first_name,
      lastName: row.last_name,
      fullName: `${row.first_name} ${row.last_name}`.trim(),
      birthDate: row.birth_date,
      relationship: row.relationship,
      relationshipCustom: row.relationship_custom,
      isPrimary: row.is_primary,
    }));
  }

  /**
   * Vérifie si un responsable légal existe par son email (avec exclusion optionnelle d'un ID pour les updates).
   */
  public static async existsByEmail(email: string, excludeId?: string): Promise<boolean> {
    const sql = excludeId
      ? 'SELECT id FROM guardians WHERE email = $1 AND id != $2 LIMIT 1'
      : 'SELECT id FROM guardians WHERE email = $1 LIMIT 1';
    const params = excludeId ? [email.trim().toLowerCase(), excludeId] : [email.trim().toLowerCase()];

    const result = await query<{ id: string }>(sql, params);
    return result.rows.length > 0;
  }

  /**
   * Enregistre un nouveau responsable légal en base de données.
   */
  public static async create(input: CreateGuardianInput): Promise<Guardian> {
    const result = await query<GuardianDbRow>(
      `INSERT INTO guardians (first_name, last_name, email, phone)
       VALUES ($1, $2, $3, $4)
       RETURNING id, first_name, last_name, email, phone, created_at, updated_at`,
      [
        input.firstName.trim(),
        input.lastName.trim(),
        input.email.toLowerCase().trim(),
        input.phone?.trim() || null,
      ]
    );

    const row = result.rows[0];
    if (!row) {
      throw new Error('Échec lors de la création du responsable légal.');
    }

    return Guardian.fromRow(row);
  }

  /**
   * Met à jour les informations d'un responsable légal.
   */
  public static async update(id: string, input: UpdateGuardianInput): Promise<Guardian> {
    const updates: string[] = [];
    const values: unknown[] = [];
    let idx = 1;

    if (input.firstName !== undefined) {
      updates.push(`first_name = $${idx++}`);
      values.push(input.firstName.trim());
    }
    if (input.lastName !== undefined) {
      updates.push(`last_name = $${idx++}`);
      values.push(input.lastName.trim());
    }
    if (input.email !== undefined) {
      updates.push(`email = $${idx++}`);
      values.push(input.email.trim().toLowerCase());
    }
    if (input.phone !== undefined) {
      updates.push(`phone = $${idx++}`);
      values.push(input.phone?.trim() || null);
    }

    if (updates.length === 0) {
      const existing = await this.getById(id);
      if (!existing) throw new Error('Responsable introuvable.');
      return existing;
    }

    updates.push(`updated_at = NOW()`);
    values.push(id);

    const sql = `
      UPDATE guardians
      SET ${updates.join(', ')}
      WHERE id = $${idx}
      RETURNING id, first_name, last_name, email, phone, created_at, updated_at
    `;

    const result = await query<GuardianDbRow>(sql, values);
    const row = result.rows[0];
    if (!row) {
      throw new Error('Échec lors de la mise à jour du responsable légal.');
    }

    return Guardian.fromRow(row);
  }
}
