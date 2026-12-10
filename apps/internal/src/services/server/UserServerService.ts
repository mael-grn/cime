import { query } from '@/utils/db';
import { User } from '@/models/User';
import type { RoleDTO } from '@/services/UserService';

export interface UserDbRow {
  id: string;
  email: string;
  first_name: string;
  last_name: string;
  role: string;
  droits?: boolean;
  is_admin?: boolean;
  is_active: boolean;
  password_hash?: string;
  last_login_at?: Date | string | null;
  created_at: Date | string;
  failed_attempts?: number;
  locked_until?: Date | string | null;
  role_label?: string;
}

export class UserServerService {
  /**
   * Récupère un utilisateur par son identifiant unique depuis la base de données.
   */
  public static async findById(id: string): Promise<User | null> {
    const result = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.password_hash, u.last_login_at, u.created_at, u.failed_attempts, u.locked_until, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
      [id]
    );
    const row = result.rows[0];
    return row ? User.fromRow(row) : null;
  }

  /**
   * Récupère tous les membres actifs de l'établissement triés par prénom et nom.
   */
  public static async findAllActive(): Promise<User[]> {
    const result = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.is_active = true ORDER BY u.first_name ASC, u.last_name ASC'
    );
    return result.rows.map((row) => User.fromRow(row));
  }

  /**
   * Récupère tous les utilisateurs enregistrés triés par date de création.
   */
  public static async findAll(): Promise<User[]> {
    const result = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id ORDER BY u.created_at ASC'
    );
    return result.rows.map((row) => User.fromRow(row));
  }

  /**
   * Récupère un utilisateur par son adresse email.
   */
  public static async findByEmail(email: string): Promise<User | null> {
    const result = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.password_hash, u.last_login_at, u.created_at, u.failed_attempts, u.locked_until, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE LOWER(u.email) = LOWER($1) LIMIT 1',
      [email]
    );
    const row = result.rows[0];
    return row ? User.fromRow(row) : null;
  }

  /**
   * Récupère la liste des rôles métier depuis la base de données.
   */
  public static async getRoles(): Promise<RoleDTO[]> {
    const result = await query<RoleDTO>(
      'SELECT id, label, description FROM roles ORDER BY label ASC'
    );
    return result.rows;
  }
}
