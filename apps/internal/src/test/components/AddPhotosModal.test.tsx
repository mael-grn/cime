import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { AddPhotosModal } from '@/components/photos/AddPhotosModal';
import type { StudentDTO } from '@/models/Student';

// Mock NotificationToast
vi.mock('@/components/ui/NotificationToast', () => ({
  notify: {
    success: vi.fn(),
    error: vi.fn(),
    info: vi.fn(),
    warning: vi.fn(),
  },
}));

describe('AddPhotosModal', () => {
  const mockStudents: StudentDTO[] = [
    {
      id: 'student-1',
      firstName: 'Alice',
      lastName: 'Dupont',
      birthDate: '2015-05-10',
      guardians: [],
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    },
    {
      id: 'student-2',
      firstName: 'Lucas',
      lastName: 'Martin',
      birthDate: '2016-02-14',
      guardians: [],
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    },
  ];

  it('devrait afficher la modale avec zone de glisser-déposer et les élèves', () => {
    render(
      <AddPhotosModal
        isOpen={true}
        onClose={vi.fn()}
        students={mockStudents}
        onPhotosUploaded={vi.fn()}
      />
    );

    expect(screen.getByText('Ajouter des photos')).toBeInTheDocument();
    expect(screen.getByText('Glissez-déposez vos photos ici')).toBeInTheDocument();
    expect(screen.getByText('Alice Dupont')).toBeInTheDocument();
    expect(screen.getByText('Lucas Martin')).toBeInTheDocument();
  });

  it('permet de sélectionner un élève', () => {
    render(
      <AddPhotosModal
        isOpen={true}
        onClose={vi.fn()}
        students={mockStudents}
        onPhotosUploaded={vi.fn()}
      />
    );

    const studentButton = screen.getByText('Alice Dupont').closest('button');
    expect(studentButton).toBeInTheDocument();

    if (studentButton) {
      fireEvent.click(studentButton);
    }

    expect(screen.getByText('1 sélectionné(s)')).toBeInTheDocument();
  });
});
