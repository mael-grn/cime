import { Guardian, type GuardianDTO } from './Guardian';

/**
 * Liens de parenté standardisés selon les spécifications.
 */
export type GuardianRelationship =
  | 'PERE'
  | 'MERE'
  | 'GRAND_PERE'
  | 'GRAND_MERE'
  | 'TUTEUR'
  | 'AUTRE';

export const RELATIONSHIP_LABELS: Record<GuardianRelationship, string> = {
  PERE: 'Père',
  MERE: 'Mère',
  TUTEUR: 'Tuteur / Tutrice légale',
  GRAND_PERE: 'Grand-père',
  GRAND_MERE: 'Grand-mère',
  AUTRE: 'Autre (préciser)',
};

/**
 * DTO pour un responsable rattaché à un élève.
 */
export interface StudentGuardianLinkDTO {
  guardian: GuardianDTO;
  relationship: GuardianRelationship;
  relationshipCustom?: string | null;
  relationshipLabel: string;
  isPrimary: boolean;
}

/**
 * DTO exposé côté UI pour un élève.
 */
export interface StudentDTO {
  id: string;
  firstName: string;
  lastName: string;
  birthDate: string; // Format YYYY-MM-DD
  age: number;
  formattedBirthDate: string;
  guardians: StudentGuardianLinkDTO[];
  createdAt: string;
  updatedAt?: string;
  fullName: string;
  initials: string;
}

/**
 * Interface des données brutes en base de données pour un élève.
 */
export interface StudentDbRow {
  id: string;
  first_name: string;
  last_name: string;
  birth_date: Date | string;
  created_at: Date | string;
  updated_at?: Date | string;
  guardians_json?: Array<{
    guardian_id: string;
    first_name: string;
    last_name: string;
    email: string;
    phone?: string | null;
    relationship: GuardianRelationship;
    relationship_custom?: string | null;
    is_primary: boolean;
    created_at: string;
  }>;
}

/**
 * Modèle Métier Orienté Objet (POO) pour les élèves.
 */
export class Student {
  private readonly _id: string;
  private _firstName: string;
  private _lastName: string;
  private _birthDate: Date;
  private _guardians: StudentGuardianLinkDTO[];
  private readonly _createdAt: Date;
  private _updatedAt?: Date;

  constructor(
    id: string,
    firstName: string,
    lastName: string,
    birthDate: Date | string,
    guardians: StudentGuardianLinkDTO[] = [],
    createdAt: Date | string = new Date(),
    updatedAt?: Date | string
  ) {
    this._id = id;
    this._firstName = firstName.trim();
    this._lastName = lastName.trim();
    this._birthDate = typeof birthDate === 'string' ? new Date(birthDate) : birthDate;
    this._guardians = guardians;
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

  public get birthDate(): Date {
    return this._birthDate;
  }

  public get guardians(): StudentGuardianLinkDTO[] {
    return this._guardians;
  }

  public get createdAt(): Date {
    return this._createdAt;
  }

  public get updatedAt(): Date | undefined {
    return this._updatedAt;
  }

  public get fullName(): string {
    return `${this._firstName} ${this._lastName}`.trim();
  }

  public get initials(): string {
    const first = this._firstName.charAt(0).toUpperCase();
    const last = this._lastName.charAt(0).toUpperCase();
    return `${first}${last}` || 'E';
  }

  /**
   * Calcule l'âge en années révolues.
   */
  public get age(): number {
    const today = new Date();
    let age = today.getFullYear() - this._birthDate.getFullYear();
    const m = today.getMonth() - this._birthDate.getMonth();
    if (m < 0 || (m === 0 && today.getDate() < this._birthDate.getDate())) {
      age--;
    }
    return Math.max(0, age);
  }

  /**
   * Formate la date de naissance au format lisible français (ex: 12 mai 2014).
   */
  public get formattedBirthDate(): string {
    return this._birthDate.toLocaleDateString('fr-FR', {
      day: 'numeric',
      month: 'long',
      year: 'numeric',
    });
  }

  /**
   * Formate la date de naissance pour input HTML date (YYYY-MM-DD).
   */
  public get isoDate(): string {
    return this._birthDate.toISOString().split('T')[0]!;
  }

  /**
   * Met à jour les informations d'identité de l'élève.
   */
  public updateDetails(firstName: string, lastName: string, birthDate: Date | string): void {
    const trimmedFirst = firstName.trim();
    const trimmedLast = lastName.trim();
    if (!trimmedFirst || !trimmedLast) {
      throw new Error('Le prénom et le nom de l’élève sont obligatoires.');
    }
    const d = typeof birthDate === 'string' ? new Date(birthDate) : birthDate;
    if (isNaN(d.getTime()) || d > new Date()) {
      throw new Error('La date de naissance est invalide ou dans le futur.');
    }
    this._firstName = trimmedFirst;
    this._lastName = trimmedLast;
    this._birthDate = d;
    this._updatedAt = new Date();
  }

  /**
   * Met à jour la liste des responsables légaux rattachés.
   */
  public setGuardians(guardians: StudentGuardianLinkDTO[]): void {
    if (!guardians || guardians.length === 0) {
      throw new Error('Au moins un responsable légal est obligatoire.');
    }
    this._guardians = guardians;
    this._updatedAt = new Date();
  }

  /**
   * Validation des données de l'élève.
   */
  public static validate(data: {
    firstName: string;
    lastName: string;
    birthDate: string;
    guardians?: Array<{ guardianId: string; relationship: string }>;
  }): { isValid: boolean; error?: string } {
    if (!data.firstName || data.firstName.trim().length === 0) {
      return { isValid: false, error: 'Le prénom de l’élève est obligatoire.' };
    }
    if (!data.lastName || data.lastName.trim().length === 0) {
      return { isValid: false, error: 'Le nom de l’élève est obligatoire.' };
    }
    if (!data.birthDate || data.birthDate.trim().length === 0) {
      return { isValid: false, error: 'La date de naissance est obligatoire.' };
    }

    const birthDateObj = new Date(data.birthDate);
    if (isNaN(birthDateObj.getTime())) {
      return { isValid: false, error: 'Date de naissance invalide.' };
    }

    if (birthDateObj > new Date()) {
      return { isValid: false, error: 'La date de naissance ne peut pas être dans le futur.' };
    }

    if (!data.guardians || data.guardians.length === 0) {
      return { isValid: false, error: 'Au moins un responsable légal est obligatoire.' };
    }

    return { isValid: true };
  }

  /**
   * Exporte un DTO sérialisable sans données sensibles.
   */
  public toDTO(): StudentDTO {
    return {
      id: this._id,
      firstName: this._firstName,
      lastName: this._lastName,
      birthDate: this.isoDate,
      age: this.age,
      formattedBirthDate: this.formattedBirthDate,
      guardians: this._guardians,
      createdAt: this._createdAt.toISOString(),
      updatedAt: this._updatedAt?.toISOString(),
      fullName: this.fullName,
      initials: this.initials,
    };
  }

  /**
   * Instancie un élève depuis une ligne PostgreSQL.
   */
  public static fromRow(row: StudentDbRow): Student {
    const guardians: StudentGuardianLinkDTO[] = (row.guardians_json || []).map((g) => {
      const guardian = new Guardian(
        g.guardian_id,
        g.first_name,
        g.last_name,
        g.email,
        g.phone,
        g.created_at
      );

      const label =
        g.relationship === 'AUTRE' && g.relationship_custom
          ? g.relationship_custom
          : RELATIONSHIP_LABELS[g.relationship] || g.relationship;

      return {
        guardian: guardian.toDTO(),
        relationship: g.relationship,
        relationshipCustom: g.relationship_custom,
        relationshipLabel: label,
        isPrimary: Boolean(g.is_primary),
      };
    });

    return new Student(
      row.id,
      row.first_name,
      row.last_name,
      row.birth_date,
      guardians,
      row.created_at,
      row.updated_at
    );
  }
}
