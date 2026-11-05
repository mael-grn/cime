import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { StudentListClient } from '@/components/students/StudentListClient';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { type StudentDTO } from '@/models/Student';

vi.mock('@/services/StudentService', () => ({
  studentService: {
    getStudents: vi.fn().mockResolvedValue([]),
    createStudent: vi.fn(),
  },
}));

vi.mock('@/services/GuardianService', () => ({
  guardianService: {
    getGuardians: vi.fn().mockResolvedValue([]),
    createGuardian: vi.fn(),
  },
}));

describe('StudentListClient Component', () => {
  const mockStudents: StudentDTO[] = [
    {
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
    },
  ];

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('renders student list and allows searching', () => {
    render(
      <NotificationProvider>
        <StudentListClient initialStudents={mockStudents} />
      </NotificationProvider>
    );

    expect(screen.getByRole('heading', { level: 1, name: 'Élèves' })).toBeInTheDocument();
    expect(screen.getByText('Lucas Martin')).toBeInTheDocument();
    expect(screen.getByText('Mère : Sophie Martin')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /Ajouter un élève/i })).toBeInTheDocument();

    // Recherche
    const searchInput = screen.getByPlaceholderText(/Rechercher par élève ou responsable/i);
    fireEvent.change(searchInput, { target: { value: 'Inexistant' } });

    expect(screen.queryByText('Lucas Martin')).not.toBeInTheDocument();
    expect(screen.getByText(/Aucun élève ne correspond à votre recherche/i)).toBeInTheDocument();
  });

  it('displays empty state when student list is empty', () => {
    render(
      <NotificationProvider>
        <StudentListClient initialStudents={[]} />
      </NotificationProvider>
    );

    expect(screen.getByText('Aucun élève inscrit')).toBeInTheDocument();
    expect(screen.getByText(/Le registre scolaire est actuellement vide/i)).toBeInTheDocument();
  });

  it('opens add student modal when clicking button', async () => {
    render(
      <NotificationProvider>
        <StudentListClient initialStudents={mockStudents} />
      </NotificationProvider>
    );

    const addBtn = screen.getByRole('button', { name: /Ajouter un élève/i });
    fireEvent.click(addBtn);

    await waitFor(() => {
      expect(screen.getByRole('heading', { level: 2, name: 'Ajouter un élève' })).toBeInTheDocument();
      expect(screen.getByText('Étape 1 sur 3')).toBeInTheDocument();
    });
  });

  it('opens lateral student drawer when clicking on a student tile', async () => {
    render(
      <NotificationProvider>
        <StudentListClient initialStudents={mockStudents} />
      </NotificationProvider>
    );

    const studentTile = screen.getByRole('button', { name: /Dossier élève de Lucas Martin/i });
    fireEvent.click(studentTile);

    await waitFor(() => {
      expect(screen.getByRole('dialog', { name: /Dossier élève/i })).toBeInTheDocument();
      expect(screen.getByDisplayValue('Lucas')).toBeInTheDocument();
      expect(screen.getByDisplayValue('Martin')).toBeInTheDocument();
    });
  });
});
