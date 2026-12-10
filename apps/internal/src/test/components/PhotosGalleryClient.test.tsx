import { describe, it, expect, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import { PhotosGalleryClient } from '@/components/photos/PhotosGalleryClient';
import type { StudentDTO } from '@/models/Student';
import type { PhotoWithUrlDTO } from '@/components/photos/PhotosGalleryClient';

vi.mock('@/components/ui/NotificationToast', () => ({
  notify: {
    success: vi.fn(),
    error: vi.fn(),
    info: vi.fn(),
    warning: vi.fn(),
  },
}));

describe('PhotosGalleryClient', () => {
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
  ];

  it('devrait afficher l’état vide si aucune photo', () => {
    render(
      <PhotosGalleryClient
        initialPhotos={[]}
        students={mockStudents}
      />
    );

    expect(screen.getByText('Galerie photos')).toBeInTheDocument();
    expect(screen.getByText('Aucune photo dans la galerie')).toBeInTheDocument();
    expect(screen.getByText('Ajouter des photos')).toBeInTheDocument();
  });

  it('devrait afficher les photos et les noms des élèves associés', () => {
    const mockPhotos: PhotoWithUrlDTO[] = [
      {
        id: 'photo-1',
        s3Key: 'students/photos/1.jpg',
        s3Bucket: 'cime-storage',
        originalName: 'classe_neige.jpg',
        mimeType: 'image/jpeg',
        sizeBytes: 2048,
        uploadedBy: 'user-1',
        studentIds: ['student-1'],
        isEncrypted: false,
        createdAt: '2026-03-01T10:00:00.000Z',
        updatedAt: '2026-03-01T10:00:00.000Z',
        downloadUrl: 'https://example.com/photo-1.jpg',
      },
    ];

    render(
      <PhotosGalleryClient
        initialPhotos={mockPhotos}
        students={mockStudents}
      />
    );

    expect(screen.getByText('classe_neige.jpg')).toBeInTheDocument();
    expect(screen.getByText('Alice Dupont')).toBeInTheDocument();
  });
});
