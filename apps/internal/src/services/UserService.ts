import { User, type UserDTO } from "@/models/User";

interface ApiResponse<T> {
  success: boolean;
  data?: T;
  user?: UserDTO;
  roles?: RoleDTO[];
  error?: string;
  errors?: string[];
}

export interface CreateUserPayload {
  email: string;
  firstName: string;
  lastName: string;
  role: string;
  droits?: boolean;
  isAdmin?: boolean;
}

export interface UpdateUserPayload {
  firstName?: string;
  lastName?: string;
  email?: string;
  role?: string;
  droits?: boolean;
  isAdmin?: boolean;
  password?: string;
}

export interface RoleDTO {
  id: string;
  label: string;
  description: string | null;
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
   * Met à jour le profil personnel de l'utilisateur connecté.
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
   * Récupère l'ensemble des membres / utilisateurs de l'école.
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
   * Récupère les détails d'un membre spécifique par son identifiant.
   */
  public async getUser(id: string): Promise<User> {
    const response = await fetch(`${this.baseUrl}/api/users/${id}`, {
      method: "GET",
      headers: {
        "Content-Type": "application/json",
      },
      cache: "no-store",
    });

    const result = (await response.json()) as ApiResponse<UserDTO>;

    if (!response.ok || !result.success || !result.data) {
      throw new Error(result.error || "Membre introuvable.");
    }

    return User.fromDTO(result.data);
  }

  /**
   * Modifie les informations d'un membre de l'établissement par un administrateur.
   */
  public async updateUser(id: string, payload: UpdateUserPayload): Promise<User> {
    const response = await fetch(`${this.baseUrl}/api/users/${id}`, {
      method: "PATCH",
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
          : "Erreur lors de la mise à jour du membre.");
      throw new Error(errorMsg);
    }

    return User.fromDTO(result.data);
  }

  /**
   * Récupère la liste des rôles métiers disponibles dans l'établissement.
   */
  public async getRoles(): Promise<RoleDTO[]> {
    const response = await fetch(`${this.baseUrl}/api/roles`, {
      method: "GET",
      headers: {
        "Content-Type": "application/json",
      },
      cache: "no-store",
    });

    const result = (await response.json()) as ApiResponse<RoleDTO[]>;

    if (!response.ok || !result.success || !result.roles) {
      throw new Error(result.error || "Erreur lors de la récupération des rôles.");
    }

    return result.roles;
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
