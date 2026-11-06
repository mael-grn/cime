import { Student, type StudentDTO, type GuardianRelationship } from '@/models/Student';

export interface CreateStudentPayload {
  firstName: string;
  lastName: string;
  birthDate: string; // YYYY-MM-DD
  guardians: Array<{
    guardianId: string;
    relationship: GuardianRelationship;
    relationshipCustom?: string;
  }>;
}

export interface UpdateStudentPayload {
  firstName?: string;
  lastName?: string;
  birthDate?: string; // YYYY-MM-DD
  guardians?: Array<{
    guardianId: string;
    relationship: GuardianRelationship;
    relationshipCustom?: string;
  }>;
}

export class StudentService {
  private readonly baseUrl: string;

  constructor(baseUrl: string = '') {
    this.baseUrl = baseUrl;
  }

  /**
   * Récupère la liste de tous les élèves avec leurs responsables légaux rattachés.
   */
  public async getStudents(): Promise<Student[]> {
    const res = await fetch(`${this.baseUrl}/api/students`, {
      method: 'GET',
      headers: {
        'Content-Type': 'application/json',
      },
      cache: 'no-store',
    });

    if (!res.ok) {
      throw new Error('Erreur lors du chargement des élèves');
    }

    const json = await res.json();
    const data: StudentDTO[] = json.students || [];

    return data.map(
      (dto) =>
        new Student(
          dto.id,
          dto.firstName,
          dto.lastName,
          dto.birthDate,
          dto.guardians,
          dto.createdAt,
          dto.updatedAt
        )
    );
  }

  /**
   * Crée un nouvel élève et l'associe à ses responsables légaux.
   */
  public async createStudent(payload: CreateStudentPayload): Promise<Student> {
    const res = await fetch(`${this.baseUrl}/api/students`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const json = await res.json();

    if (!res.ok) {
      throw new Error(json.error || 'Erreur lors de l’ajout de l’élève');
    }

    const dto: StudentDTO = json.student;
    return new Student(
      dto.id,
      dto.firstName,
      dto.lastName,
      dto.birthDate,
      dto.guardians,
      dto.createdAt,
      dto.updatedAt
    );
  }

  /**
   * Récupère un élève par son identifiant unique.
   */
  public async getStudentById(id: string): Promise<Student> {
    const res = await fetch(`${this.baseUrl}/api/students/${id}`, {
      method: 'GET',
      headers: {
        'Content-Type': 'application/json',
      },
      cache: 'no-store',
    });

    if (!res.ok) {
      throw new Error('Erreur lors du chargement de l’élève');
    }

    const json = await res.json();
    const dto: StudentDTO = json.student;
    return new Student(
      dto.id,
      dto.firstName,
      dto.lastName,
      dto.birthDate,
      dto.guardians,
      dto.createdAt,
      dto.updatedAt
    );
  }

  /**
   * Met à jour les informations d'un élève existant.
   */
  public async updateStudent(id: string, payload: UpdateStudentPayload): Promise<Student> {
    const res = await fetch(`${this.baseUrl}/api/students/${id}`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const json = await res.json();

    if (!res.ok) {
      throw new Error(json.error || 'Erreur lors de la mise à jour de l’élève');
    }

    const dto: StudentDTO = json.student;
    return new Student(
      dto.id,
      dto.firstName,
      dto.lastName,
      dto.birthDate,
      dto.guardians,
      dto.createdAt,
      dto.updatedAt
    );
  }
}

export const studentService = new StudentService();
