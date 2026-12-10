export type InquiryStatus = 'PENDING' | 'CONTACTED' | 'ARCHIVED';

export interface InquiryDTO {
  id: string;
  fullName: string;
  email: string;
  phone?: string;
  program: string;
  message: string;
  status: InquiryStatus;
  createdAt: string;
}

export interface CreateInquiryInput {
  fullName: string;
  email: string;
  phone?: string;
  program: string;
  message: string;
}

export interface ValidationResult {
  isValid: boolean;
  errors: string[];
}

/**
 * Modèle métier POO représentant une demande d'information ou de contact.
 * Encapsulation stricte et règles de validation intégrées.
 */
export class Inquiry {
  private readonly _id: string;
  private _fullName: string;
  private _email: string;
  private _phone?: string;
  private _program: string;
  private _message: string;
  private _status: InquiryStatus;
  private readonly _createdAt: Date;

  constructor(
    id: string,
    fullName: string,
    email: string,
    program: string,
    message: string,
    phone?: string,
    status: InquiryStatus = 'PENDING',
    createdAt: Date = new Date()
  ) {
    this._id = id;
    this._fullName = fullName.trim();
    this._email = email.trim().toLowerCase();
    this._phone = phone?.trim();
    this._program = program.trim();
    this._message = message.trim();
    this._status = status;
    this._createdAt = createdAt;
  }

  public get id(): string {
    return this._id;
  }

  public get fullName(): string {
    return this._fullName;
  }

  public get email(): string {
    return this._email;
  }

  public get phone(): string | undefined {
    return this._phone;
  }

  public get program(): string {
    return this._program;
  }

  public get message(): string {
    return this._message;
  }

  public get status(): InquiryStatus {
    return this._status;
  }

  public get createdAt(): Date {
    return this._createdAt;
  }

  /**
   * Valide les règles métier applicables à une demande de contact.
   */
  public validate(): ValidationResult {
    const errors: string[] = [];

    if (this._fullName.length < 2) {
      errors.push('Le nom complet doit contenir au moins 2 caractères.');
    }

    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(this._email)) {
      errors.push('L’adresse email fournie est invalide.');
    }

    if (this._program.length < 2) {
      errors.push('Le programme sélectionné est requis.');
    }

    if (this._message.length < 10) {
      errors.push('Le message doit contenir au moins 10 caractères.');
    }

    if (this._phone && !/^[+0-9\s.-]{6,20}$/.test(this._phone)) {
      errors.push('Le format du numéro de téléphone est invalide.');
    }

    return {
      isValid: errors.length === 0,
      errors,
    };
  }

  /**
   * Marque la demande comme traitée / contactée.
   */
  public markAsContacted(): void {
    if (this._status === 'ARCHIVED') {
      throw new Error('Impossible de modifier le statut d’une demande archivée.');
    }
    this._status = 'CONTACTED';
  }

  /**
   * Archive la demande.
   */
  public archive(): void {
    this._status = 'ARCHIVED';
  }

  /**
   * Exporte l'objet sous forme de DTO sécurisé pour l'exposition API / client.
   */
  public toDTO(): InquiryDTO {
    return {
      id: this._id,
      fullName: this._fullName,
      email: this._email,
      phone: this._phone,
      program: this._program,
      message: this._message,
      status: this._status,
      createdAt: this._createdAt.toISOString(),
    };
  }

  public toJSON(): InquiryDTO {
    return this.toDTO();
  }

  /**
   * Instancie un modèle à partir d'un DTO.
   */
  public static fromDTO(dto: InquiryDTO): Inquiry {
    return new Inquiry(
      dto.id,
      dto.fullName,
      dto.email,
      dto.program,
      dto.message,
      dto.phone,
      dto.status,
      new Date(dto.createdAt)
    );
  }
}
