import { NextResponse } from 'next/server';
import { z } from 'zod';
import { Inquiry } from '@/models/Inquiry';

// Schéma de validation Zod strict
const createInquirySchema = z.object({
  fullName: z.string().min(2, 'Le nom complet doit contenir au moins 2 caractères'),
  email: z.string().email('Format d’adresse email invalide'),
  phone: z.string().optional(),
  program: z.string().min(2, 'Le programme est requis'),
  message: z.string().min(10, 'Le message doit contenir au moins 10 caractères'),
});

// Mémoire simulée pour la démonstration / tests de la couche API
const storedInquiries: Inquiry[] = [];

export async function POST(request: Request) {
  try {
    const rawBody: unknown = await request.json();
    const parseResult = createInquirySchema.safeParse(rawBody);

    if (!parseResult.success) {
      const errorMessages = parseResult.error.errors.map((err) => err.message);
      return NextResponse.json(
        {
          success: false,
          error: 'Validation échouée',
          errors: errorMessages,
        },
        { status: 400 }
      );
    }

    const { fullName, email, phone, program, message } = parseResult.data;

    // Instanciation du modèle POO
    const newInquiry = new Inquiry(
      crypto.randomUUID(),
      fullName,
      email,
      program,
      message,
      phone
    );

    // Validation métier via la méthode du Modèle
    const validation = newInquiry.validate();
    if (!validation.isValid) {
      return NextResponse.json(
        {
          success: false,
          error: 'Règles métier non respectées',
          errors: validation.errors,
        },
        { status: 422 }
      );
    }

    storedInquiries.push(newInquiry);

    // Règle de sécurité : exposition stricte via toDTO()
    return NextResponse.json(
      {
        success: true,
        data: newInquiry.toDTO(),
      },
      { status: 201 }
    );
  } catch {
    return NextResponse.json(
      {
        success: false,
        error: 'Erreur interne du serveur lors du traitement de la demande.',
      },
      { status: 500 }
    );
  }
}

export async function GET() {
  try {
    return NextResponse.json(
      {
        success: true,
        data: storedInquiries.map((inquiry) => inquiry.toDTO()),
      },
      { status: 200 }
    );
  } catch {
    return NextResponse.json(
      {
        success: false,
        error: 'Erreur lors de la récupération des demandes.',
      },
      { status: 500 }
    );
  }
}
