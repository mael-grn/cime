import bcrypt from "bcryptjs";

export type UserRole = "ADMIN" | "TEACHER" | "STUDENT" | "STAFF";

export type Permission =
  | "MANAGE_USERS"
  | "VIEW_USERS"
  | "MANAGE_COURSES"
  | "SUBMIT_GRADES"
  | "VIEW_GRADES"
  | "SYSTEM_SETTINGS";

export interface UserDTO {
  id: string;
  email: string;
  firstName: string;
  lastName: string;
  role: UserRole;
  isActive: boolean;
  lastLoginAt?: string;
  createdAt: string;
}

export interface CreateUserInput {
  email: string;
  passwordHash: string;
  firstName: string;
  lastName: string;
  role?: UserRole;
}

/**
 * Modèle POO représentant un utilisateur interne de l'école (Intranet / ERP).
 * Encapsule l'état sensible (mot de passe haché) et intègre le contrôle d'accès RBAC
 * ainsi que la protection contre les attaques par force brute.
 */
export class User {
  private readonly _id: string;
  private _email: string;
  private _passwordHash?: string;
  private _firstName: string;
  private _lastName: string;
  private _role: UserRole;
  private _isActive: boolean;
  private _lastLoginAt?: Date;
  private readonly _createdAt: Date;
  private _failedAttempts: number;
  private _lockedUntil?: Date;

  constructor(
    id: string,
    email: string,
    firstName: string,
    lastName: string,
    role: UserRole = "STUDENT",
    isActive: boolean = true,
    passwordHash?: string,
    lastLoginAt?: Date,
    createdAt: Date = new Date(),
    failedAttempts: number = 0,
    lockedUntil?: Date,
  ) {
    this._id = id;
    this._email = email.trim().toLowerCase();
    this._firstName = firstName.trim();
    this._lastName = lastName.trim();
    this._role = role;
    this._isActive = isActive;
    this._passwordHash = passwordHash;
    this._lastLoginAt = lastLoginAt;
    this._createdAt = createdAt;
    this._failedAttempts = failedAttempts;
    this._lockedUntil = lockedUntil;
  }

  public get id(): string {
    return this._id;
  }

  public get email(): string {
    return this._email;
  }

  public get firstName(): string {
    return this._firstName;
  }

  public get lastName(): string {
    return this._lastName;
  }

  public get role(): UserRole {
    return this._role;
  }

  public get isActive(): boolean {
    return this._isActive;
  }

  public get lastLoginAt(): Date | undefined {
    return this._lastLoginAt;
  }

  public get createdAt(): Date {
    return this._createdAt;
  }

  public get failedAttempts(): number {
    return this._failedAttempts;
  }

  public get lockedUntil(): Date | undefined {
    return this._lockedUntil;
  }

  public getFullName(): string {
    return `${this._firstName} ${this._lastName}`;
  }

  /**
   * Vérifie si le compte est temporairement verrouillé pour cause de tentatives excessives.
   */
  public isLocked(): boolean {
    if (!this._lockedUntil) {
      return false;
    }
    return this._lockedUntil.getTime() > Date.now();
  }

  /**
   * Incrémente les tentatives infructueuses et verrouille le compte si le seuil est atteint.
   */
  public recordFailedAttempt(
    maxAttempts: number = 5,
    lockDurationMinutes: number = 15,
  ): void {
    this._failedAttempts += 1;
    if (this._failedAttempts >= maxAttempts) {
      const lockUntil = new Date(Date.now() + lockDurationMinutes * 60 * 1000);
      this._lockedUntil = lockUntil;
    }
  }

  /**
   * Réinitialise le compteur d'échecs après une connexion réussie.
   */
  public resetFailedAttempts(): void {
    this._failedAttempts = 0;
    this._lockedUntil = undefined;
  }

  /**
   * Vérifie si l'utilisateur possède une permission donnée selon son rôle (RBAC).
   */
  public hasPermission(permission: Permission): boolean {
    if (!this._isActive || this.isLocked()) {
      return false;
    }

    switch (this._role) {
      case "ADMIN":
        return true;
      case "TEACHER":
        return [
          "VIEW_USERS",
          "MANAGE_COURSES",
          "SUBMIT_GRADES",
          "VIEW_GRADES",
        ].includes(permission);
      case "STAFF":
        return ["VIEW_USERS", "MANAGE_COURSES"].includes(permission);
      case "STUDENT":
        return ["VIEW_GRADES"].includes(permission);
      default:
        return false;
    }
  }

  /**
   * Vérifie la concordance d'un mot de passe en clair avec le hash (bcrypt ou hash direct).
   */
  public verifyPassword(candidate: string): boolean {
    if (!this._passwordHash) {
      return false;
    }
    if (this._passwordHash === candidate) {
      return true;
    }
    try {
      return bcrypt.compareSync(candidate, this._passwordHash);
    } catch {
      return false;
    }
  }

  /**
   * Vérification asynchrone sécurisée du mot de passe via bcrypt.
   */
  public async verifyPasswordAsync(plainPassword: string): Promise<boolean> {
    if (!this._passwordHash) {
      return false;
    }
    if (this._passwordHash === plainPassword) {
      return true;
    }
    try {
      return await bcrypt.compare(plainPassword, this._passwordHash);
    } catch {
      return false;
    }
  }

  /**
   * Désactive l'utilisateur (ex: départ de l'établissement).
   */
  public deactivate(): void {
    this._isActive = false;
  }

  /**
   * Réactive l'utilisateur.
   */
  public activate(): void {
    this._isActive = true;
  }

  /**
   * Met à jour la date de dernière connexion et réinitialise les tentatives infructueuses.
   */
  public recordLogin(timestamp: Date = new Date()): void {
    this._lastLoginAt = timestamp;
    this.resetFailedAttempts();
  }

  /**
   * Valide les invariants de l'entité utilisateur.
   */
  public validate(): { isValid: boolean; errors: string[] } {
    const errors: string[] = [];
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

    if (!emailRegex.test(this._email)) {
      errors.push("Format d’adresse email invalide.");
    }
    if (this._firstName.length < 2) {
      errors.push("Le prénom doit comporter au moins 2 caractères.");
    }
    if (this._lastName.length < 2) {
      errors.push("Le nom doit comporter au moins 2 caractères.");
    }

    return {
      isValid: errors.length === 0,
      errors,
    };
  }

  /**
   * Sécurisation : Exporte un DTO épuré SANS le hash de mot de passe ni métadonnées internes.
   */
  public toDTO(): UserDTO {
    return {
      id: this._id,
      email: this._email,
      firstName: this._firstName,
      lastName: this._lastName,
      role: this._role,
      isActive: this._isActive,
      lastLoginAt: this._lastLoginAt?.toISOString(),
      createdAt: this._createdAt.toISOString(),
    };
  }

  public toJSON(): UserDTO {
    return this.toDTO();
  }

  /**
   * Reconstitue un modèle à partir d'un DTO (côté client ou service).
   */
  public static fromDTO(dto: UserDTO): User {
    return new User(
      dto.id,
      dto.email,
      dto.firstName,
      dto.lastName,
      dto.role,
      dto.isActive,
      undefined,
      dto.lastLoginAt ? new Date(dto.lastLoginAt) : undefined,
      new Date(dto.createdAt),
    );
  }

  /**
   * Reconstitue un modèle depuis une ligne de la base de données PostgreSQL.
   */
  public static fromRow(row: {
    id: string;
    email: string;
    first_name: string;
    last_name: string;
    role: UserRole;
    is_active: boolean;
    password_hash?: string;
    last_login_at?: Date | string | null;
    created_at: Date | string;
    failed_attempts?: number;
    locked_until?: Date | string | null;
  }): User {
    return new User(
      row.id,
      row.email,
      row.first_name,
      row.last_name,
      row.role,
      row.is_active,
      row.password_hash,
      row.last_login_at ? new Date(row.last_login_at) : undefined,
      new Date(row.created_at),
      row.failed_attempts || 0,
      row.locked_until ? new Date(row.locked_until) : undefined,
    );
  }
}
