import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { StudentDrawer } from '@/components/students/StudentDrawer';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { Student, type StudentDTO } from '@/models/Student';
import { Guardian } from '@/models/Guardian';
import * as studentServiceModule from '@/services/StudentService';

vi.mock('@/services/StudentService', () => ({
  studentService: {
    updateStudent: vi.fn(),
  },
}));

describe('StudentDrawer Component', () => {
  const mockGuardian = new Guardian('g-1', 'Marie', 'Curie', 'marie@example.fr');
  const mockStudent = new Student('s-1', 'Pierre', 'Curie', '2015-05-15', [
    {
      guardian: mockGuardian.toDTO(),
      relationship: 'PERE',
      relationshipLabel: 'Père',
      isPrimary: true,
    },
  ]);
  const studentDTO: StudentDTO = mockStudent.toDTO();

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('renders student identity and guardian details', () => {
    render(
      <NotificationProvider>
        <StudentDrawer
          isOpen={true}
          onClose={vi.fn()}
          student={studentDTO}
          onStudentUpdated={vi.fn()}
        />
      </NotificationProvider>
    );

    expect(screen.getByRole('dialog', { name: /Dossier élève/i })).toBeInTheDocument();
    expect(screen.getByDisplayValue('Pierre')).toBeInTheDocument();
    expect(screen.getByDisplayValue('Curie')).toBeInTheDocument();
    expect(screen.getByDisplayValue('2015-05-15')).toBeInTheDocument();
    expect(screen.getByText('Marie Curie')).toBeInTheDocument();
  });

  it('submits updated student information and triggers onStudentUpdated', async () => {
    const handleUpdated = vi.fn();
    const handleClose = vi.fn();

    const updatedStudent = new Student('s-1', 'Pierre-Modifié', 'Curie', '2015-05-15', [
      {
        guardian: mockGuardian.toDTO(),
        relationship: 'MERE',
        relationshipLabel: 'Mère',
        isPrimary: true,
      },
    ]);

    vi.mocked(studentServiceModule.studentService.updateStudent).mockResolvedValue(updatedStudent);

    render(
      <NotificationProvider>
        <StudentDrawer
          isOpen={true}
          onClose={handleClose}
          student={studentDTO}
          onStudentUpdated={handleUpdated}
        />
      </NotificationProvider>
    );

    // Modifier le prénom
    fireEvent.change(screen.getByLabelText('Prénom'), { target: { value: 'Pierre-Modifié' } });

    // Changer le statut vers "Mère"
    fireEvent.click(screen.getByRole('button', { name: 'Mère' }));

    // Soumettre
    fireEvent.click(screen.getByRole('button', { name: /Enregistrer les modifications/i }));

    await waitFor(() => {
      expect(studentServiceModule.studentService.updateStudent).toHaveBeenCalledWith(
        's-1',
        expect.objectContaining({
          firstName: 'Pierre-Modifié',
          guardians: expect.arrayContaining([
            expect.objectContaining({ relationship: 'MERE' }),
          ]),
        })
      );
      expect(handleUpdated).toHaveBeenCalledWith(updatedStudent.toDTO());
      expect(handleClose).toHaveBeenCalled();
    });
  });

  it('does not render when student is null or isOpen is false', () => {
    const { container } = render(
      <NotificationProvider>
        <StudentDrawer
          isOpen={false}
          onClose={vi.fn()}
          student={null}
          onStudentUpdated={vi.fn()}
        />
      </NotificationProvider>
    );

    expect(container.querySelector('[role="dialog"]')).not.toBeInTheDocument();
  });
});
