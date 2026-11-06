import { query } from '@/utils/db';
import { Guardian, type GuardianDbRow } from '@/models/Guardian';

export interface CreateGuardianInput {
  firstName: string;
  lastName: string;
  email: string;
  phone?: string | null;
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
   * Vérifie si un responsable légal existe par son email.
   */
  public static async existsByEmail(email: string): Promise<boolean> {
    const result = await query<{ id: string }>(
      'SELECT id FROM guardians WHERE email = $1 LIMIT 1',
      [email.trim().toLowerCase()]
    );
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
}
