import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { AddStudentModal } from '@/components/students/AddStudentModal';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { Guardian } from '@/models/Guardian';
import { Student } from '@/models/Student';
import * as guardianServiceModule from '@/services/GuardianService';
import * as studentServiceModule from '@/services/StudentService';

vi.mock('@/services/GuardianService', () => ({
  guardianService: {
    getGuardians: vi.fn(),
    createGuardian: vi.fn(),
  },
}));

vi.mock('@/services/StudentService', () => ({
  studentService: {
    getStudents: vi.fn(),
    createStudent: vi.fn(),
  },
}));

describe('AddStudentModal Component', () => {
  const mockGuardian = new Guardian(
    'g-1',
    'Marie',
    'Curie',
    'marie.curie@example.com'
  );

  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(guardianServiceModule.guardianService.getGuardians).mockResolvedValue([mockGuardian]);
  });

  it('progresses through all 3 steps and submits student successfully', async () => {
    const onStudentAdded = vi.fn();
    const onClose = vi.fn();

    const createdStudent = new Student('s-created', 'Pierre', 'Curie', '2015-05-15', [
      {
        guardian: mockGuardian.toDTO(),
        relationship: 'PERE',
        relationshipLabel: 'Père',
        isPrimary: true,
      },
    ]);
    vi.mocked(studentServiceModule.studentService.createStudent).mockResolvedValue(createdStudent);

    render(
      <NotificationProvider>
        <AddStudentModal isOpen={true} onClose={onClose} onStudentAdded={onStudentAdded} />
      </NotificationProvider>
    );

    // Étape 1 : Identité
    expect(screen.getByRole('progressbar')).toHaveAttribute('aria-valuenow', '1');
    const nextBtn1 = screen.getByRole('button', { name: /Suivant/i });
    expect(nextBtn1).toBeDisabled();

    fireEvent.change(screen.getByLabelText('Prénom'), { target: { value: 'Pierre' } });
    fireEvent.change(screen.getByLabelText('Nom'), { target: { value: 'Curie' } });
    fireEvent.change(screen.getByLabelText('Date de naissance'), { target: { value: '2015-05-15' } });

    expect(nextBtn1).toBeEnabled();
    fireEvent.click(nextBtn1);

    // Étape 2 : Responsables légaux
    await waitFor(() => {
      expect(screen.getByRole('progressbar')).toHaveAttribute('aria-valuenow', '2');
      expect(screen.getByText('Marie Curie')).toBeInTheDocument();
    });

    const nextBtn2 = screen.getByRole('button', { name: /Suivant/i });
    expect(nextBtn2).toBeDisabled(); // 0 sélectionné

    // Sélection du responsable
    fireEvent.click(screen.getByText('Marie Curie'));

    await waitFor(() => {
      expect(nextBtn2).toBeEnabled();
      expect(screen.getByText('1 responsable(s) sélectionné(s)')).toBeInTheDocument();
    });

    fireEvent.click(nextBtn2);

    // Étape 3 : Liens de parenté
    await waitFor(() => {
      expect(screen.getByRole('progressbar')).toHaveAttribute('aria-valuenow', '3');
      expect(screen.getByRole('button', { name: 'Père' })).toBeInTheDocument();
    });

    // Choisir "Père"
    fireEvent.click(screen.getByRole('button', { name: 'Père' }));

    // Soumission
    const submitBtn = screen.getByRole('button', { name: /Enregistrer l’élève/i });
    fireEvent.click(submitBtn);

    await waitFor(() => {
      expect(studentServiceModule.studentService.createStudent).toHaveBeenCalledWith({
        firstName: 'Pierre',
        lastName: 'Curie',
        birthDate: '2015-05-15',
        guardians: [
          {
            guardianId: 'g-1',
            relationship: 'PERE',
            relationshipCustom: undefined,
          },
        ],
      });
    });

    // Animation plein écran déclenchée
    await waitFor(() => {
      expect(screen.getByText('Élève enregistré avec succès !')).toBeInTheDocument();
    });
  });

  it('allows inline creation of a new guardian on step 2', async () => {
    render(
      <NotificationProvider>
        <AddStudentModal isOpen={true} onClose={vi.fn()} onStudentAdded={vi.fn()} />
      </NotificationProvider>
    );

    // Étape 1
    fireEvent.change(screen.getByLabelText('Prénom'), { target: { value: 'Paul' } });
    fireEvent.change(screen.getByLabelText('Nom'), { target: { value: 'Verlaine' } });
    fireEvent.change(screen.getByLabelText('Date de naissance'), { target: { value: '2016-03-30' } });
    fireEvent.click(screen.getByRole('button', { name: /Suivant/i }));

    // Étape 2 : Clic sur "Nouveau"
    await waitFor(() => {
      expect(screen.getByRole('progressbar')).toHaveAttribute('aria-valuenow', '2');
    });

    const newBtn = screen.getByRole('button', { name: /Nouveau/i });
    fireEvent.click(newBtn);

    await waitFor(() => {
      expect(screen.getByText('Créer un nouveau responsable')).toBeInTheDocument();
    });

    const newlyCreated = new Guardian('g-new', 'Arthur', 'Rimbaud', 'arthur@poesie.fr');
    vi.mocked(guardianServiceModule.guardianService.createGuardian).mockResolvedValue(newlyCreated);

    fireEvent.change(screen.getByPlaceholderText('Prénom'), { target: { value: 'Arthur' } });
    fireEvent.change(screen.getByPlaceholderText('Nom'), { target: { value: 'Rimbaud' } });
    fireEvent.change(screen.getByPlaceholderText(/Adresse email/i), { target: { value: 'arthur@poesie.fr' } });

    fireEvent.click(screen.getByRole('button', { name: 'Ajouter' }));

    await waitFor(() => {
      expect(guardianServiceModule.guardianService.createGuardian).toHaveBeenCalledWith({
        firstName: 'Arthur',
        lastName: 'Rimbaud',
        email: 'arthur@poesie.fr',
      });
      expect(screen.getByText('Arthur Rimbaud')).toBeInTheDocument();
    });
  });
});
