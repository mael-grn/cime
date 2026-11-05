import { NextResponse } from 'next/server';
import { z } from 'zod';
import { User } from '@/models/User';

const createUserSchema = z.object({
  email: z.string().email('Format d’adresse email invalide'),
  firstName: z.string().min(2, 'Le prénom doit contenir au moins 2 caractères'),
  lastName: z.string().min(2, 'Le nom doit contenir au moins 2 caractères'),
  role: z.string().min(1, 'Le rôle est obligatoire'),
  isAdmin: z.boolean().default(false),
});

// Mock initial des utilisateurs pour le démarrage / démo
const initialUsers: User[] = [
  new User(
    'usr-001',
    'direction@ecole.fr',
    'Hélène',
    'Vasseur',
    'DIRECTOR',
    true, // Administrateur
    true,
    '$2b$12$eX4mpL3HashD1r3ct10nS3cur3'
  ),
  new User(
    'usr-002',
    'prof.ia@ecole.fr',
    'Marc',
    'Dubois',
    'TEACHER',
    false, // Non administrateur
    true,
    '$2b$12$eX4mpL3HashPr0f14S3cur3'
  ),
  new User(
    'usr-003',
    'cuisinier@ecole.fr',
    'Pierre',
    'Gagnaire',
    'COOK',
    false, // Non administrateur
    true,
    '$2b$12$eX4mpL3HashCuisin13rS3cur3'
  ),
  new User(
    'usr-004',
    'etudiant.1@ecole.fr',
    'Léa',
    'Moreau',
    'STUDENT',
    false, // Non administrateur
    true,
    '$2b$12$eX4mpL3HashEtud14ntS3cur3'
  ),
];

export async function GET() {
  try {
    // Exposition stricte via toDTO() pour garantir l'absence de fuite du hash
    return NextResponse.json(
      {
        success: true,
        data: initialUsers.map((user) => user.toDTO()),
      },
      { status: 200 }
    );
  } catch {
    return NextResponse.json(
      {
        success: false,
        error: 'Erreur lors de la récupération des utilisateurs.',
      },
      { status: 500 }
    );
  }
}

export async function POST(request: Request) {
  try {
    const rawBody: unknown = await request.json();
    const parseResult = createUserSchema.safeParse(rawBody);

    if (!parseResult.success) {
      const errors = parseResult.error.errors.map((e) => e.message);
      return NextResponse.json(
        {
          success: false,
          error: 'Validation échouée',
          errors,
        },
        { status: 400 }
      );
    }

    const { email, firstName, lastName, role, isAdmin } = parseResult.data;

    // Vérification d'unicité
    const existing = initialUsers.find((u) => u.email.toLowerCase() === email.toLowerCase());
    if (existing) {
      return NextResponse.json(
        {
          success: false,
          error: 'Un utilisateur avec cette adresse email existe déjà.',
        },
        { status: 409 }
      );
    }

    // Instanciation du Modèle POO
    const newUser = new User(
      crypto.randomUUID(),
      email,
      firstName,
      lastName,
      role,
      isAdmin,
      true
    );

    initialUsers.push(newUser);

    return NextResponse.json(
      {
        success: true,
        data: newUser.toDTO(),
      },
      { status: 201 }
    );
  } catch {
    return NextResponse.json(
      {
        success: false,
        error: 'Erreur lors de la création de l’utilisateur.',
      },
      { status: 500 }
    );
  }
}
