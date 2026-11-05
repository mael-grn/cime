import { User, type UserDTO } from "@/models/User";

interface ApiResponse<T> {
  success: boolean;
  data?: T;
  user?: UserDTO;
  error?: string;
  errors?: string[];
}

export interface CreateUserPayload {
  email: string;
  firstName: string;
  lastName: string;
  role: string;
  isAdmin?: boolean;
}

export interface LoginPayload {
  email: string;
  password: string;
}

/**
 * Service gérant les opérations API liées aux utilisateurs et à l'authentification.
 * Retourne exclusivement des instances de la classe POO User.
 */
export class UserService {
  private readonly baseUrl: string;

  constructor(baseUrl: string = "") {
    this.baseUrl = baseUrl;
  }

  /**
   * Authentifie un utilisateur via l'API interne.
   * Le cookie de session sécurisé (httpOnly) est configuré automatiquement par le serveur.
   */
  public async login(payload: LoginPayload): Promise<User> {
    const response = await fetch(`${this.baseUrl}/api/auth/login`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });

    const result = (await response.json()) as ApiResponse<UserDTO>;

    if (!response.ok || !result.success || !result.user) {
      const errorMsg =
        result.error ||
        (result.errors && result.errors.length > 0
          ? result.errors.join(", ")
          : "Échec de connexion.");
      throw new Error(errorMsg);
    }

    return User.fromDTO(result.user);
  }

  /**
   * Déconnecte l'utilisateur en révoquant le cookie de session sécurisé.
   */
  public async logout(): Promise<void> {
    const response = await fetch(`${this.baseUrl}/api/auth/logout`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
    });

    if (!response.ok) {
      throw new Error("Erreur lors de la déconnexion.");
    }
  }

  /**
   * Récupère l'utilisateur actuellement connecté via son cookie de session.
   */
  public async getCurrentUser(): Promise<User | null> {
    try {
      const response = await fetch(`${this.baseUrl}/api/auth/me`, {
        method: "GET",
        headers: {
          "Content-Type": "application/json",
        },
        cache: "no-store",
      });

      if (!response.ok) {
        return null;
      }

      const result = (await response.json()) as ApiResponse<UserDTO>;
      if (!result.success || !result.user) {
        return null;
      }

      return User.fromDTO(result.user);
    } catch {
      return null;
    }
  }

  /**
   * Met à jour le profil de l'utilisateur connecté (seul un ADMIN a les droits d'édition).
   */
  public async updateProfile(payload: { firstName: string; lastName: string; email: string }): Promise<User> {
    const response = await fetch(`${this.baseUrl}/api/auth/profile`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const result = (await response.json()) as ApiResponse<UserDTO>;

    if (!response.ok || !result.success || !result.user) {
      const errorMsg =
        result.error ||
        (result.errors && result.errors.length > 0
          ? result.errors.join(', ')
          : 'Erreur lors de la mise à jour du profil.');
      throw new Error(errorMsg);
    }

    return User.fromDTO(result.user);
  }

  /**
   * Récupère l'ensemble des utilisateurs de l'école.
   */
  public async getUsers(): Promise<User[]> {
    const response = await fetch(`${this.baseUrl}/api/users`, {
      method: "GET",
      headers: {
        "Content-Type": "application/json",
      },
      cache: "no-store",
    });

    const result = (await response.json()) as ApiResponse<UserDTO[]>;

    if (!response.ok || !result.success || !result.data) {
      throw new Error(
        result.error || "Erreur lors de la récupération des utilisateurs.",
      );
    }

    return result.data.map((dto) => User.fromDTO(dto));
  }

  /**
   * Crée un nouvel utilisateur au sein de l'établissement.
   */
  public async createUser(payload: CreateUserPayload): Promise<User> {
    const response = await fetch(`${this.baseUrl}/api/users`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });

    const result = (await response.json()) as ApiResponse<UserDTO>;

    if (!response.ok || !result.success || !result.data) {
      const errorMsg =
        result.error ||
        (result.errors && result.errors.length > 0
          ? result.errors.join(", ")
          : "Impossible de créer l’utilisateur.");
      throw new Error(errorMsg);
    }

    return User.fromDTO(result.data);
  }
}

export const userService = new UserService();
