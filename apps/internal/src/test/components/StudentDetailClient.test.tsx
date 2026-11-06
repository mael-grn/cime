import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { StudentDetailClient } from '@/components/students/StudentDetailClient';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { Student, type StudentDTO } from '@/models/Student';
import * as studentServiceModule from '@/services/StudentService';

vi.mock('@/services/StudentService', () => ({
  studentService: {
    updateStudent: vi.fn(),
  },
}));

describe('StudentDetailClient Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const mockStudent: StudentDTO = {
    id: 's-1',
    firstName: 'Lucas',
    lastName: 'Martin',
    birthDate: '2014-06-12',
    age: 11,
    formattedBirthDate: '12 juin 2014',
    guardians: [
      {
        guardian: {
          id: 'g-1',
          firstName: 'Sophie',
          lastName: 'Martin',
          email: 'sophie.m@example.com',
          phone: '0600000000',
          createdAt: '2026-01-01T00:00:00Z',
          fullName: 'Sophie Martin',
          initials: 'SM',
        },
        relationship: 'MERE',
        relationshipLabel: 'Mère',
        isPrimary: true,
      },
    ],
    createdAt: '2026-01-01T00:00:00Z',
    fullName: 'Lucas Martin',
    initials: 'LM',
  };

  it('renders student detail in read-only mode by default without inputs', () => {
    render(
      <NotificationProvider>
        <StudentDetailClient initialStudent={mockStudent} canEdit={true} />
      </NotificationProvider>
    );

    expect(screen.getByRole('heading', { level: 1, name: 'Lucas Martin' })).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /Retour aux élèves/i })).toHaveAttribute(
      'href',
      '/secure/eleves'
    );
    // En mode lecture, les textes sont affichés directement et non dans des inputs
    expect(screen.queryByDisplayValue('Lucas')).not.toBeInTheDocument();
    expect(screen.queryByDisplayValue('Martin')).not.toBeInTheDocument();
    expect(screen.getByText('Lucas')).toBeInTheDocument();
    expect(screen.getByText('Martin')).toBeInTheDocument();
    expect(screen.getByText('Sophie Martin')).toBeInTheDocument();

    // Bouton modifier présent pour un admin
    expect(screen.getByRole('button', { name: /Modifier/i })).toBeInTheDocument();
  });

  it('hides edit button when canEdit is false', () => {
    render(
      <NotificationProvider>
        <StudentDetailClient initialStudent={mockStudent} canEdit={false} />
      </NotificationProvider>
    );

    expect(screen.queryByRole('button', { name: /Modifier/i })).not.toBeInTheDocument();
  });

  it('toggles edit mode, enables validate button only on modification, and submits', async () => {
    const updatedStudentInstance = new Student(
      's-1',
      'Lucas Modifié',
      'Martin',
      '2014-06-12',
      mockStudent.guardians,
      mockStudent.createdAt,
      '2026-01-02T00:00:00Z'
    );

    vi.spyOn(studentServiceModule.studentService, 'updateStudent').mockResolvedValue(
      updatedStudentInstance
    );

    render(
      <NotificationProvider>
        <StudentDetailClient initialStudent={mockStudent} canEdit={true} />
      </NotificationProvider>
    );

    // Clic sur Modifier
    const editBtn = screen.getByRole('button', { name: /Modifier/i });
    fireEvent.click(editBtn);

    // Bouton Ajouter pour les responsables légaux
    expect(screen.getByRole('button', { name: /Ajouter/i })).toBeInTheDocument();
    // Bouton de suppression pour le responsable légal
    expect(screen.getByRole('button', { name: /Retirer Sophie Martin/i })).toBeInTheDocument();

    // Vérifier les boutons Annuler et Valider
    const cancelBtn = screen.getByRole('button', { name: /Annuler/i });
    const validateBtn = screen.getByRole('button', { name: /Valider/i });
    expect(cancelBtn).toBeInTheDocument();
    expect(validateBtn).toBeInTheDocument();

    // Au départ sans changement, le bouton Valider est désactivé
    expect(validateBtn).toBeDisabled();

    // Modification d'un champ
    const firstNameInput = screen.getByDisplayValue('Lucas');
    fireEvent.change(firstNameInput, { target: { value: 'Lucas Modifié' } });

    // Le bouton Valider devient actif
    expect(validateBtn).not.toBeDisabled();

    // Validation
    fireEvent.click(validateBtn);

    await waitFor(() => {
      expect(studentServiceModule.studentService.updateStudent).toHaveBeenCalledWith(
        's-1',
        expect.objectContaining({
          firstName: 'Lucas Modifié',
          lastName: 'Martin',
          birthDate: '2014-06-12',
        })
      );
    });
  });
});
