import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { EstablishmentSettings } from '@/components/settings/EstablishmentSettings';
import type { UserDTO } from '@/models/User';

describe('EstablishmentSettings Component', () => {
  const mockMembers: UserDTO[] = [
    {
      id: 'usr-1',
      email: 'marc.dubois@ecole.fr',
      firstName: 'Marc',
      lastName: 'Dubois',
      role: 'TEACHER',
      roleLabel: 'Enseignant',
      isAdmin: false,
      isActive: true,
      createdAt: '2026-01-01T10:00:00.000Z',
    },
    {
      id: 'usr-2',
      email: 'claire.leroy@ecole.fr',
      firstName: 'Claire',
      lastName: 'Leroy',
      role: 'SECRETARY',
      roleLabel: 'Secrétaire',
      isAdmin: false,
      isActive: true,
      createdAt: '2026-01-01T10:00:00.000Z',
    },
  ];

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('renders members list without school name input section', () => {
    render(<EstablishmentSettings initialMembers={mockMembers} />);

    expect(screen.getByText("Membres de l'établissement")).toBeInTheDocument();
    expect(screen.queryByLabelText(/Dénomination officielle/i)).not.toBeInTheDocument();
    expect(screen.getByText('Marc Dubois')).toBeInTheDocument();
    expect(screen.getByText('Claire Leroy')).toBeInTheDocument();
  });

  it('filters members based on search input', async () => {
    render(<EstablishmentSettings initialMembers={mockMembers} />);

    const searchInput = screen.getByLabelText('Rechercher un membre');
    fireEvent.change(searchInput, { target: { value: 'Marc' } });

    expect(screen.getByText('Marc Dubois')).toBeInTheDocument();
    await waitFor(() => {
      expect(screen.queryByText('Claire Leroy')).not.toBeInTheDocument();
    });
  });
});
