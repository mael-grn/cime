import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { GuardianListClient } from '@/components/guardians/GuardianListClient';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import type { GuardianDTO } from '@/models/Guardian';

const mockPush = vi.fn();
vi.mock('next/navigation', () => ({
  useRouter: () => ({
    push: mockPush,
  }),
}));

describe('GuardianListClient Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const mockGuardians: GuardianDTO[] = [
    {
      id: 'g-1',
      firstName: 'Sophie',
      lastName: 'Dubois',
      fullName: 'Sophie Dubois',
      email: 'sophie.d@example.fr',
      phone: '0611223344',
      initials: 'SD',
      createdAt: '2026-01-01T00:00:00.000Z',
    },
    {
      id: 'g-2',
      firstName: 'Pierre',
      lastName: 'Moreau',
      fullName: 'Pierre Moreau',
      email: 'pierre.m@example.fr',
      phone: null,
      initials: 'PM',
      createdAt: '2026-01-01T00:00:00.000Z',
    },
  ];

  it('renders list of guardians and allows searching', () => {
    render(
      <NotificationProvider>
        <GuardianListClient initialGuardians={mockGuardians} />
      </NotificationProvider>
    );

    expect(screen.getByRole('heading', { level: 1, name: 'Parents' })).toBeInTheDocument();
    expect(screen.getByText('2 parents')).toBeInTheDocument();
    expect(screen.getByText('Sophie Dubois')).toBeInTheDocument();
    expect(screen.getByText('Pierre Moreau')).toBeInTheDocument();

    const searchInput = screen.getByPlaceholderText(/Rechercher/i);
    fireEvent.change(searchInput, { target: { value: 'Inexistant' } });

    expect(screen.queryByText('Sophie Dubois')).not.toBeInTheDocument();
    expect(screen.queryByText('Pierre Moreau')).not.toBeInTheDocument();
    expect(screen.getByText(/Aucun responsable ne correspond à votre recherche/i)).toBeInTheDocument();
  });

  it('navigates to guardian detail page when clicking on card', () => {
    render(
      <NotificationProvider>
        <GuardianListClient initialGuardians={mockGuardians} />
      </NotificationProvider>
    );

    const card = screen.getByText('Sophie Dubois');
    fireEvent.click(card);

    expect(mockPush).toHaveBeenCalledWith('/secure/parents/g-1');
  });

  it('opens add guardian modal when clicking on action button', () => {
    render(
      <NotificationProvider>
        <GuardianListClient initialGuardians={mockGuardians} />
      </NotificationProvider>
    );

    const addBtn = screen.getByRole('button', { name: /Ajouter un responsable/i });
    fireEvent.click(addBtn);

    expect(screen.getByText('Nouveau responsable légal')).toBeInTheDocument();
  });
});
