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

// Mock URL.createObjectURL et revokeObjectURL
globalThis.URL.createObjectURL = vi.fn(() => 'blob:mock-url');
globalThis.URL.revokeObjectURL = vi.fn();

describe('AddPhotosModal', () => {
  const mockStudents: StudentDTO[] = [
    {
      id: 'student-1',
      firstName: 'Alice',
      lastName: 'Dupont',
      fullName: 'Alice Dupont',
      initials: 'AD',
      age: 10,
      birthDate: '2015-05-10',
      formattedBirthDate: '10 mai 2015',
      guardians: [],
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    },
    {
      id: 'student-2',
      firstName: 'Lucas',
      lastName: 'Martin',
      fullName: 'Lucas Martin',
      initials: 'LM',
      age: 10,
      birthDate: '2016-02-14',
      formattedBirthDate: '14 février 2016',
      guardians: [],
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    },
  ];

  it('devrait afficher la modale avec l’étape 1 (import des photos) et pas de sélecteur d’élèves d’emblée', () => {
    render(
      <AddPhotosModal
        isOpen={true}
        onClose={vi.fn()}
        students={mockStudents}
        onPhotosUploaded={vi.fn()}
      />
    );

    expect(screen.getByText('Ajouter des photos')).toBeInTheDocument();
    expect(screen.getAllByText('Sélection des photos').length).toBeGreaterThan(0);
    expect(screen.getByText('Glissez-déposez vos photos ici')).toBeInTheDocument();
    const nextBtn = screen.getByText("Continuer vers l'association").closest('button');
    expect(nextBtn).toBeDisabled();
    // Les élèves ne sont pas affichés en étape 1
    expect(screen.queryByText('Alice Dupont')).not.toBeInTheDocument();
  });

  it('permet de passer à l’étape 2 après ajout de fichiers et d’associer 0 ou plusieurs élèves', () => {
    render(
      <AddPhotosModal
        isOpen={true}
        onClose={vi.fn()}
        students={mockStudents}
        onPhotosUploaded={vi.fn()}
      />
    );

    // Simuler le dépôt ou la sélection d'un fichier
    const file = new File(['dummy'], 'photo1.jpg', { type: 'image/jpeg' });
    const dropzone = screen.getByText('Glissez-déposez vos photos ici').closest('div');
    if (dropzone) {
      fireEvent.drop(dropzone, {
        dataTransfer: {
          files: [file],
        },
      });
    }

    expect(screen.getByText('photo1.jpg')).toBeInTheDocument();
    const nextBtn = screen.getByText("Continuer vers l'association");
    expect(nextBtn).not.toBeDisabled();

    // Passer à l'étape 2
    fireEvent.click(nextBtn);

    // Étape 2 visible
    expect(screen.getAllByText('Association aux élèves (optionnel)').length).toBeGreaterThan(0);
    expect(screen.getByText('Alice Dupont')).toBeInTheDocument();
    expect(screen.getByText('Aucun élève associé (la photo sera stockée sans lien direct)')).toBeInTheDocument();

    // Associer Alice Dupont
    const studentBtn = screen.getByText('Alice Dupont').closest('button');
    if (studentBtn) {
      fireEvent.click(studentBtn);
    }

    expect(screen.getByText('1 élève(s) associé(s)')).toBeInTheDocument();
  });
});
