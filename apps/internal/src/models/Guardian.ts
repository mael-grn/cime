/**
 * DTO représentant un responsable légal exposé au client / composants UI.
 */
export interface GuardianDTO {
  id: string;
  firstName: string;
  lastName: string;
  email: string;
  phone?: string | null;
  createdAt: string;
  updatedAt?: string;
  fullName: string;
  initials: string;
}

/**
 * Interface des données brutes en base de données pour un responsable légal.
 */
export interface GuardianDbRow {
  id: string;
  first_name: string;
  last_name: string;
  email: string;
  phone?: string | null;
  created_at: Date | string;
  updated_at?: Date | string;
}

/**
 * Modèle Métier Orienté Objet (POO) pour les responsables légaux.
 * Encapsule la logique métier, la validation et la transformation des données.
 */
export class Guardian {
  private readonly _id: string;
  private _firstName: string;
  private _lastName: string;
  private _email: string;
  private _phone: string | null;
  private readonly _createdAt: Date;
  private _updatedAt?: Date;

  constructor(
    id: string,
    firstName: string,
    lastName: string,
    email: string,
    phone?: string | null,
    createdAt: Date | string = new Date(),
    updatedAt?: Date | string
  ) {
    this._id = id;
    this._firstName = firstName.trim();
    this._lastName = lastName.trim();
    this._email = email.trim().toLowerCase();
    this._phone = phone ? phone.trim() : null;
    this._createdAt = typeof createdAt === 'string' ? new Date(createdAt) : createdAt;
    this._updatedAt = updatedAt
      ? typeof updatedAt === 'string'
        ? new Date(updatedAt)
        : updatedAt
      : undefined;
  }

  public get id(): string {
    return this._id;
  }

  public get firstName(): string {
    return this._firstName;
  }

  public get lastName(): string {
    return this._lastName;
  }

  public get email(): string {
    return this._email;
  }

  public get phone(): string | null {
    return this._phone;
  }

  public get createdAt(): Date {
    return this._createdAt;
  }

  public get updatedAt(): Date | undefined {
    return this._updatedAt;
  }

  /**
   * Retourne le nom complet au format "Prénom Nom".
   */
  public get fullName(): string {
    return `${this._firstName} ${this._lastName}`.trim();
  }

  /**
   * Retourne les initiales majuscules (ex: "Jean Dupont" -> "JD").
   */
  public get initials(): string {
    const first = this._firstName.charAt(0).toUpperCase();
    const last = this._lastName.charAt(0).toUpperCase();
    return `${first}${last}` || 'R';
  }

  /**
   * Valide le format d'une adresse email.
   */
  public static isValidEmail(email: string): boolean {
    const re = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    return re.test(email.trim());
  }

  /**
   * Valide les données requises pour la création d'un responsable.
   */
  public static validate(data: { firstName: string; lastName: string; email: string }): {
    isValid: boolean;
    error?: string;
  } {
    if (!data.firstName || data.firstName.trim().length === 0) {
      return { isValid: false, error: 'Le prénom est obligatoire.' };
    }
    if (!data.lastName || data.lastName.trim().length === 0) {
      return { isValid: false, error: 'Le nom est obligatoire.' };
    }
    if (!data.email || !this.isValidEmail(data.email)) {
      return { isValid: false, error: 'Adresse email invalide.' };
    }
    return { isValid: true };
  }

  /**
   * Transforme l'instance en DTO sécurisé pour exposition client.
   */
  public toDTO(): GuardianDTO {
    return {
      id: this._id,
      firstName: this._firstName,
      lastName: this._lastName,
      email: this._email,
      phone: this._phone,
      createdAt: this._createdAt.toISOString(),
      updatedAt: this._updatedAt?.toISOString(),
      fullName: this.fullName,
      initials: this.initials,
    };
  }

  /**
   * Instancie un Guardian à partir d'une ligne de base de données PostgreSQL.
   */
  public static fromRow(row: GuardianDbRow): Guardian {
    return new Guardian(
      row.id,
      row.first_name,
      row.last_name,
      row.email,
      row.phone,
      row.created_at,
      row.updated_at
    );
  }
}
