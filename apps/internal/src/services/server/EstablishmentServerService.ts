import { query } from '@/utils/db';
import { getSchoolName } from '@/utils/env';

export class EstablishmentServerService {
  /**
   * Récupère le nom de l'établissement depuis la base de données (ou valeur d'environnement par défaut).
   */
  public static async getName(): Promise<string> {
    const result = await query<{ value: string }>(
      "SELECT value FROM establishment_settings WHERE key = 'name' LIMIT 1"
    );
    return result.rows[0]?.value || getSchoolName();
  }

  /**
   * Met à jour ou insère le nom de l'établissement en base de données.
   */
  public static async updateName(name: string): Promise<string> {
    await query(
      `INSERT INTO establishment_settings (key, value, updated_at) 
       VALUES ('name', $1, NOW()) 
       ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = NOW()`,
      [name]
    );
    return name;
  }
}
