export interface StudentPhotoDTO {
  id: string;
  s3Key: string;
  s3Bucket: string;
  originalName: string;
  mimeType: string;
  sizeBytes: number;
  uploadedBy: string;
  kmsKeyId?: string | null;
  isEncrypted: boolean;
  studentIds: string[];
  createdAt: string;
  updatedAt: string;
}

export interface CreateStudentPhotoInput {
  id?: string;
  s3Key: string;
  s3Bucket: string;
  originalName: string;
  mimeType: string;
  sizeBytes: number;
  uploadedBy: string;
  studentIds: string[];
  kmsKeyId?: string | null;
  isEncrypted?: boolean;
  createdAt?: Date;
  updatedAt?: Date;
}

/**
 * Modèle POO représentant une photo d'élève dans l'architecture CIME.
 * Encapsule la validation métier (types MIME autorisés, limites de taille, associations d'élèves).
 */
export class StudentPhoto {
  private readonly _id: string;
  private readonly _s3Key: string;
  private readonly _s3Bucket: string;
  private readonly _originalName: string;
  private readonly _mimeType: string;
  private readonly _sizeBytes: number;
  private readonly _uploadedBy: string;
  private readonly _kmsKeyId: string | null;
  private readonly _isEncrypted: boolean;
  private _studentIds: string[];
  private readonly _createdAt: Date;
  private readonly _updatedAt: Date;

  public static readonly ALLOWED_MIME_TYPES = [
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/heic',
    'image/heif',
  ];

  public static readonly MAX_FILE_SIZE_BYTES = 15 * 1024 * 1024; // 15 Mo max par photo

  constructor(input: CreateStudentPhotoInput) {
    if (!input.s3Key || input.s3Key.trim().length === 0) {
      throw new Error('La clé de stockage S3 est obligatoire.');
    }
    if (!input.originalName || input.originalName.trim().length === 0) {
      throw new Error('Le nom original du fichier est obligatoire.');
    }
    if (!input.mimeType || !StudentPhoto.ALLOWED_MIME_TYPES.includes(input.mimeType.toLowerCase())) {
      throw new Error(
        `Type MIME non autorisé (${input.mimeType}). Formats autorisés : JPG, PNG, WEBP, HEIC.`
      );
    }
    if (input.sizeBytes <= 0) {
      throw new Error('La taille du fichier doit être strictement supérieure à 0 octet.');
    }
    if (input.sizeBytes > StudentPhoto.MAX_FILE_SIZE_BYTES) {
      throw new Error(
        `Le fichier dépasse la taille maximale autorisée de ${StudentPhoto.MAX_FILE_SIZE_BYTES / (1024 * 1024)} Mo.`
      );
    }
    if (!input.uploadedBy) {
      throw new Error("L'identifiant de l'auteur de l'upload est obligatoire.");
    }
    if (!input.studentIds || input.studentIds.length === 0) {
      throw new Error('La photo doit être rattachée à au moins un élève.');
    }

    this._id = input.id || crypto.randomUUID();
    this._s3Key = input.s3Key;
    this._s3Bucket = input.s3Bucket;
    this._originalName = input.originalName;
    this._mimeType = input.mimeType.toLowerCase();
    this._sizeBytes = input.sizeBytes;
    this._uploadedBy = input.uploadedBy;
    this._kmsKeyId = input.kmsKeyId || null;
    this._isEncrypted = input.isEncrypted ?? false;
    this._studentIds = [...new Set(input.studentIds)];
    this._createdAt = input.createdAt || new Date();
    this._updatedAt = input.updatedAt || new Date();
  }

  // Getters
  public get id(): string {
    return this._id;
  }

  public get s3Key(): string {
    return this._s3Key;
  }

  public get s3Bucket(): string {
    return this._s3Bucket;
  }

  public get originalName(): string {
    return this._originalName;
  }

  public get mimeType(): string {
    return this._mimeType;
  }

  public get sizeBytes(): number {
    return this._sizeBytes;
  }

  public get uploadedBy(): string {
    return this._uploadedBy;
  }

  public get kmsKeyId(): string | null {
    return this._kmsKeyId;
  }

  public get isEncrypted(): boolean {
    return this._isEncrypted;
  }

  public get studentIds(): string[] {
    return [...this._studentIds];
  }

  public get createdAt(): Date {
    return this._createdAt;
  }

  public get updatedAt(): Date {
    return this._updatedAt;
  }

  /**
   * Vérifie si la photo est associée à un élève donné.
   */
  public isAssociatedWithStudent(studentId: string): boolean {
    return this._studentIds.includes(studentId);
  }

  /**
   * Associe un nouvel élève à cette photo.
   */
  public addStudentAssociation(studentId: string): void {
    if (!studentId) return;
    if (!this._studentIds.includes(studentId)) {
      this._studentIds.push(studentId);
    }
  }

  /**
   * Convertit l'instance en DTO sécurisé pour la sérialisation / réponse JSON.
   */
  public toDTO(): StudentPhotoDTO {
    return {
      id: this._id,
      s3Key: this._s3Key,
      s3Bucket: this._s3Bucket,
      originalName: this._originalName,
      mimeType: this._mimeType,
      sizeBytes: this._sizeBytes,
      uploadedBy: this._uploadedBy,
      kmsKeyId: this._kmsKeyId,
      isEncrypted: this._isEncrypted,
      studentIds: [...this._studentIds],
      createdAt: this._createdAt.toISOString(),
      updatedAt: this._updatedAt.toISOString(),
    };
  }
}
