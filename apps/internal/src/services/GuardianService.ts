import { Guardian, type GuardianDTO } from '@/models/Guardian';

export interface CreateGuardianPayload {
  firstName: string;
  lastName: string;
  email: string;
  phone?: string;
}

export interface UpdateGuardianPayload {
  firstName?: string;
  lastName?: string;
  email?: string;
  phone?: string | null;
}

export interface GuardianWithStudentsDTO extends GuardianDTO {
  students: Array<{
    studentId: string;
    firstName: string;
    lastName: string;
    fullName: string;
    birthDate: string;
    relationship: string;
    relationshipCustom?: string | null;
    isPrimary: boolean;
  }>;
}

export class GuardianService {
  private readonly baseUrl: string;

  constructor(baseUrl: string = '') {
    this.baseUrl = baseUrl;
  }

  /**
   * Récupère la liste de tous les responsables légaux enregistrés.
   */
  public async getGuardians(): Promise<Guardian[]> {
    const res = await fetch(`${this.baseUrl}/api/guardians`, {
      method: 'GET',
      headers: {
        'Content-Type': 'application/json',
      },
      cache: 'no-store',
    });

    if (!res.ok) {
      throw new Error('Erreur lors du chargement des responsables légaux');
    }

    const json = await res.json();
    const data: GuardianDTO[] = json.guardians || [];

    return data.map(
      (dto) =>
        new Guardian(
          dto.id,
          dto.firstName,
          dto.lastName,
          dto.email,
          dto.phone,
          dto.createdAt,
          dto.updatedAt
        )
    );
  }

  /**
   * Récupère un responsable légal par son ID (avec ses élèves rattachés).
   */
  public async getGuardianById(id: string): Promise<GuardianWithStudentsDTO> {
    const res = await fetch(`${this.baseUrl}/api/guardians/${id}`, {
      method: 'GET',
      headers: {
        'Content-Type': 'application/json',
      },
      cache: 'no-store',
    });

    if (!res.ok) {
      const json = await res.json().catch(() => ({}));
      throw new Error(json.error || 'Erreur lors de la récupération du responsable');
    }

    const json = await res.json();
    return json.guardian;
  }

  /**
   * Enregistre un nouveau responsable légal.
   */
  public async createGuardian(payload: CreateGuardianPayload): Promise<Guardian> {
    const res = await fetch(`${this.baseUrl}/api/guardians`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const json = await res.json();

    if (!res.ok) {
      throw new Error(json.error || 'Erreur lors de la création du responsable légal');
    }

    const dto: GuardianDTO = json.guardian;
    return new Guardian(
      dto.id,
      dto.firstName,
      dto.lastName,
      dto.email,
      dto.phone,
      dto.createdAt,
      dto.updatedAt
    );
  }

  /**
   * Met à jour les informations d'un responsable légal.
   */
  public async updateGuardian(id: string, payload: UpdateGuardianPayload): Promise<GuardianDTO> {
    const res = await fetch(`${this.baseUrl}/api/guardians/${id}`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const json = await res.json();

    if (!res.ok) {
      throw new Error(json.error || 'Erreur lors de la modification du responsable légal');
    }

    return json.guardian;
  }
}

export const guardianService = new GuardianService();
