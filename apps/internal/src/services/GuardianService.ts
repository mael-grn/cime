import { Guardian, type GuardianDTO } from '@/models/Guardian';

export interface CreateGuardianPayload {
  firstName: string;
  lastName: string;
  email: string;
  phone?: string;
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
}

export const guardianService = new GuardianService();
