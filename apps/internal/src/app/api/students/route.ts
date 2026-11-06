import { NextResponse } from 'next/server';
import { z } from 'zod';
import { StudentServerService } from '@/services/server/StudentServerService';
import { verifyAuthSession } from '@/utils/serverAuth';

const createStudentSchema = z.object({
  firstName: z.string().min(1, 'Le prénom est obligatoire'),
  lastName: z.string().min(1, 'Le nom est obligatoire'),
  birthDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Format de date invalide (YYYY-MM-DD)'),
  guardians: z
    .array(
      z.object({
        guardianId: z.string().uuid('Identifiant de responsable invalide'),
        relationship: z.enum(['PERE', 'MERE', 'GRAND_PERE', 'GRAND_MERE', 'TUTEUR', 'AUTRE']),
        relationshipCustom: z.string().optional().nullable(),
      })
    )
    .min(1, 'Au moins un responsable légal est obligatoire'),
});

export async function GET() {
  try {
    const auth = await verifyAuthSession();
    if (!auth.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Non authentifié.' },
        { status: auth.status || 401 }
      );
    }

    const students = await StudentServerService.getAll();

    return NextResponse.json({
      success: true,
      students: students.map((s) => s.toDTO()),
    });
  } catch (error) {
    console.error('Erreur GET /api/students:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la récupération des élèves.' },
      { status: 500 }
    );
  }
}

export async function POST(request: Request) {
  try {
    const auth = await verifyAuthSession();
    if (!auth.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Non authentifié.' },
        { status: auth.status || 401 }
      );
    }

    const body = await request.json();
    const parsed = createStudentSchema.safeParse(body);

    if (!parsed.success) {
      return NextResponse.json(
        { success: false, error: parsed.error.issues[0]?.message || 'Données invalides.' },
        { status: 400 }
      );
    }

    const { firstName, lastName, birthDate, guardians } = parsed.data;

    // Validation date
    const dateObj = new Date(birthDate);
    if (isNaN(dateObj.getTime()) || dateObj > new Date()) {
      return NextResponse.json(
        { success: false, error: 'La date de naissance ne peut pas être dans le futur.' },
        { status: 400 }
      );
    }

    const student = await StudentServerService.create({
      firstName,
      lastName,
      birthDate,
      guardians: guardians.map((g) => ({
        guardianId: g.guardianId,
        relationship: g.relationship,
        relationshipCustom: g.relationshipCustom ?? undefined,
      })),
    });

    return NextResponse.json(
      {
        success: true,
        student: student.toDTO(),
      },
      { status: 201 }
    );
  } catch (error) {
    console.error('Erreur POST /api/students:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la création de l’élève.' },
      { status: 500 }
    );
  }
}
