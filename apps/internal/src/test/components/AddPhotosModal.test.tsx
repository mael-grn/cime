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

  it('devrait afficher la modale avec hauteur fixe et zone de dépôt en étape 1', () => {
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
    const nextBtn = screen.getByText("Continuer vers l'association").closest('button');
    expect(nextBtn).toBeDisabled();
    // Le bouton tout effacer a été supprimé
    expect(screen.queryByText('Tout effacer')).not.toBeInTheDocument();
  });

  it('affiche les photos en vignette masquée avec possibilité de clic pour supprimer', async () => {
    render(
      <AddPhotosModal
        isOpen={true}
        onClose={vi.fn()}
        students={mockStudents}
        onPhotosUploaded={vi.fn()}
      />
    );

    const file = new File(['dummy'], 'vacances.jpg', { type: 'image/jpeg' });
    const dropzone = screen.getByText('Glissez-déposez vos photos ici').closest('div');
    if (dropzone) {
      fireEvent.drop(dropzone, {
        dataTransfer: {
          files: [file],
        },
      });
    }

    // Attente du décodage asynchrone des photos
    const title = await screen.findByText('Photos sélectionnées (1)');
    expect(title).toBeInTheDocument();

    const photoThumb = await screen.findByLabelText('Supprimer vacances.jpg');
    expect(photoThumb).toBeInTheDocument();

    // Au clic, suppression de la photo
    fireEvent.click(photoThumb);
    expect(screen.queryByLabelText('Supprimer vacances.jpg')).not.toBeInTheDocument();
    expect(screen.queryByText('Photos sélectionnées (1)')).not.toBeInTheDocument();
  });

  it('permet de continuer vers l’étape 2 et associer des élèves', async () => {
    render(
      <AddPhotosModal
        isOpen={true}
        onClose={vi.fn()}
        students={mockStudents}
        onPhotosUploaded={vi.fn()}
      />
    );

    const file = new File(['dummy'], 'photo1.jpg', { type: 'image/jpeg' });
    const dropzone = screen.getByText('Glissez-déposez vos photos ici').closest('div');
    if (dropzone) {
      fireEvent.drop(dropzone, {
        dataTransfer: {
          files: [file],
        },
      });
    }

    // Attendre que la photo soit prête
    await screen.findByText('Photos sélectionnées (1)');

    const nextBtn = screen.getByText("Continuer vers l'association").closest('button');
    expect(nextBtn).not.toBeDisabled();
    if (nextBtn) {
      fireEvent.click(nextBtn);
    }

    expect(screen.getByText('Alice Dupont')).toBeInTheDocument();
  });
});
