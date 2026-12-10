import { Inquiry, type CreateInquiryInput, type InquiryDTO } from '@/models/Inquiry';

interface ApiResponse<T> {
  success: boolean;
  data?: T;
  error?: string;
  errors?: string[];
}

/**
 * Service gérant les interactions avec l'API des demandes d'information (Inquiries).
 * Retourne systématiquement des instances du modèle POO Inquiry.
 */
export class InquiryService {
  private readonly baseUrl: string;

  constructor(baseUrl: string = '') {
    this.baseUrl = baseUrl;
  }

  /**
   * Soumet une nouvelle demande d'information via l'API.
   */
  public async submitInquiry(input: CreateInquiryInput): Promise<Inquiry> {
    const response = await fetch(`${this.baseUrl}/api/inquiries`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(input),
    });

    const result = (await response.json()) as ApiResponse<InquiryDTO>;

    if (!response.ok || !result.success || !result.data) {
      const errorMessage =
        result.error ||
        (result.errors && result.errors.length > 0
          ? result.errors.join(', ')
          : 'Une erreur est survenue lors de l’envoi de la demande.');
      throw new Error(errorMessage);
    }

    return Inquiry.fromDTO(result.data);
  }

  /**
   * Récupère la liste des demandes.
   */
  public async getInquiries(): Promise<Inquiry[]> {
    const response = await fetch(`${this.baseUrl}/api/inquiries`, {
      method: 'GET',
      headers: {
        'Content-Type': 'application/json',
      },
      cache: 'no-store',
    });

    const result = (await response.json()) as ApiResponse<InquiryDTO[]>;

    if (!response.ok || !result.success || !result.data) {
      throw new Error(result.error || 'Impossible de récupérer les demandes.');
    }

    return result.data.map((dto) => Inquiry.fromDTO(dto));
  }
}

export const inquiryService = new InquiryService();
