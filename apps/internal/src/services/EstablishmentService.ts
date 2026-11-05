export interface EstablishmentSettings {
  name: string;
}

interface ApiResponse<T> {
  success: boolean;
  settings?: T;
  error?: string;
  errors?: string[];
}

export class EstablishmentService {
  private readonly baseUrl: string;

  constructor(baseUrl: string = '') {
    this.baseUrl = baseUrl;
  }

  public async getSettings(): Promise<EstablishmentSettings> {
    const response = await fetch(`${this.baseUrl}/api/settings/establishment`, {
      method: 'GET',
      headers: {
        'Content-Type': 'application/json',
      },
      cache: 'no-store',
    });

    const result = (await response.json()) as ApiResponse<EstablishmentSettings>;

    if (!response.ok || !result.success || !result.settings) {
      throw new Error(result.error || 'Erreur lors de la récupération des paramètres.');
    }

    return result.settings;
  }

  public async updateSettings(payload: EstablishmentSettings): Promise<EstablishmentSettings> {
    const response = await fetch(`${this.baseUrl}/api/settings/establishment`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const result = (await response.json()) as ApiResponse<EstablishmentSettings>;

    if (!response.ok || !result.success || !result.settings) {
      const errorMsg =
        result.error ||
        (result.errors && result.errors.length > 0
          ? result.errors.join(', ')
          : 'Impossible de mettre à jour le nom de l’établissement.');
      throw new Error(errorMsg);
    }

    return result.settings;
  }
}

export const establishmentService = new EstablishmentService();
