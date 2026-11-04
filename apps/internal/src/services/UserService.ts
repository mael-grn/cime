import { User, type UserDTO, type UserRole } from '@/models/User';

interface ApiResponse<T> {
  success: boolean;
  data?: T;
  error?: string;
  errors?: string[];
}

export interface CreateUserPayload {
  email: string;
  firstName: string;
  lastName: string;
  role: UserRole;
}

/**
 * Service gérant les opérations API liées aux utilisateurs.
 * Retourne exclusivement des instances de la classe POO User.
 */
export class UserService {
  private readonly baseUrl: string;

  constructor(baseUrl: string = '') {
    this.baseUrl = baseUrl;
  }

  /**
   * Récupère l'ensemble des utilisateurs de l'école.
   */
  public async getUsers(): Promise<User[]> {
    const response = await fetch(`${this.baseUrl}/api/users`, {
      method: 'GET',
      headers: {
        'Content-Type': 'application/json',
      },
      cache: 'no-store',
    });

    const result = (await response.json()) as ApiResponse<UserDTO[]>;

    if (!response.ok || !result.success || !result.data) {
      throw new Error(result.error || 'Erreur lors de la récupération des utilisateurs.');
    }

    return result.data.map((dto) => User.fromDTO(dto));
  }

  /**
   * Crée un nouvel utilisateur au sein de l'établissement.
   */
  public async createUser(payload: CreateUserPayload): Promise<User> {
    const response = await fetch(`${this.baseUrl}/api/users`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const result = (await response.json()) as ApiResponse<UserDTO>;

    if (!response.ok || !result.success || !result.data) {
      const errorMsg =
        result.error ||
        (result.errors && result.errors.length > 0
          ? result.errors.join(', ')
          : 'Impossible de créer l’utilisateur.');
      throw new Error(errorMsg);
    }

    return User.fromDTO(result.data);
  }
}

export const userService = new UserService();
