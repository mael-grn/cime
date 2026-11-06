import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { EstablishmentSettings } from '@/components/settings/EstablishmentSettings';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { establishmentService } from '@/services/EstablishmentService';
import type { UserDTO } from '@/models/User';

const mockCurrentUser: UserDTO = {
  id: 'usr-admin',
  email: 'admin@ecole.fr',
  firstName: 'Admin',
  lastName: 'Super',
  role: 'DIRECTOR',
  isAdmin: true,
  isActive: true,
  createdAt: new Date().toISOString(),
  roleLabel: 'Direction',
};

const mockMembers: UserDTO[] = [
  {
    id: 'usr-1',
    email: 'marc.dubois@ecole.fr',
    firstName: 'Marc',
    lastName: 'Dubois',
    role: 'TEACHER',
    isAdmin: false,
    isActive: true,
    createdAt: new Date().toISOString(),
    roleLabel: 'Enseignant',
  },
];

describe('EstablishmentSettings Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('renders school name input and members list', () => {
    render(
      <EstablishmentSettings
        initialSchoolName="École des Métiers"
        initialMembers={mockMembers}
        currentUser={mockCurrentUser}
      />
    );

    expect(screen.getByLabelText('Dénomination officielle')).toHaveProperty(
      'value',
      'École des Métiers'
    );
    expect(screen.getByText('Marc Dubois')).toBeDefined();
  });

  it('allows administrator to update establishment name and disables button when unchanged', async () => {
    const handleUpdated = vi.fn();
    vi.spyOn(establishmentService, 'updateSettings').mockResolvedValueOnce({
      name: 'Nouveau Campus 2026',
    });

    render(
      <NotificationProvider>
        <EstablishmentSettings
          initialSchoolName="École des Métiers"
          initialMembers={mockMembers}
          currentUser={mockCurrentUser}
          onSchoolNameUpdated={handleUpdated}
        />
      </NotificationProvider>
    );

    const submitBtn = screen.getByRole('button', { name: 'Enregistrer' });
    const input = screen.getByLabelText('Dénomination officielle');

    // Initially disabled because name is unchanged
    expect(submitBtn).toBeDisabled();

    // Type same name (with whitespace) -> still disabled
    fireEvent.change(input, { target: { value: 'École des Métiers  ' } });
    expect(submitBtn).toBeDisabled();

    // Type a new name -> becomes enabled
    fireEvent.change(input, { target: { value: 'Nouveau Campus 2026' } });
    expect(submitBtn).not.toBeDisabled();

    fireEvent.click(submitBtn);

    await waitFor(() => {
      expect(establishmentService.updateSettings).toHaveBeenCalledWith({
        name: 'Nouveau Campus 2026',
      });
      expect(handleUpdated).toHaveBeenCalledWith('Nouveau Campus 2026');
    });

    expect(await screen.findByText('Nom de l’établissement enregistré.')).toBeDefined();

    // After successful save, button is disabled again because input matches new saved name
    expect(submitBtn).toBeDisabled();
  });

  it('opens member drawer when clicking on a member', async () => {
    render(
      <EstablishmentSettings
        initialSchoolName="École des Métiers"
        initialMembers={mockMembers}
        currentUser={mockCurrentUser}
      />
    );

    const memberBtn = screen.getByRole('button', { name: /Marc Dubois/i });
    fireEvent.click(memberBtn);

    expect(await screen.findByText('Fiche du membre')).toBeDefined();
  });

  it('filters members in real-time when typing in search bar', async () => {
    const extraMembers: UserDTO[] = [
      ...mockMembers,
      {
        id: 'usr-2',
        email: 'sophie.martin@ecole.fr',
        firstName: 'Sophie',
        lastName: 'Martin',
        role: 'DIRECTOR',
        isAdmin: true,
        isActive: true,
        createdAt: new Date().toISOString(),
        roleLabel: 'Direction',
      },
    ];

    render(
      <EstablishmentSettings
        initialSchoolName="École des Métiers"
        initialMembers={extraMembers}
        currentUser={mockCurrentUser}
      />
    );

    expect(screen.getByText('Marc Dubois')).toBeInTheDocument();
    expect(screen.getByText('Sophie Martin')).toBeInTheDocument();

    const searchInput = screen.getByPlaceholderText('Rechercher un membre...');
    fireEvent.change(searchInput, { target: { value: 'Sophie' } });

    await waitFor(() => {
      expect(screen.queryByText('Marc Dubois')).not.toBeInTheDocument();
    });
    expect(screen.getByText('Sophie Martin')).toBeInTheDocument();

    // Clear search
    const clearBtn = screen.getByLabelText('Effacer la recherche');
    fireEvent.click(clearBtn);

    await waitFor(() => {
      expect(screen.getByText('Marc Dubois')).toBeInTheDocument();
    });
    expect(screen.getByText('Sophie Martin')).toBeInTheDocument();

    // Non-matching search
    fireEvent.change(searchInput, { target: { value: 'Inexistant' } });
    await waitFor(() => {
      expect(screen.getByText(/Aucun membre ne correspond à « Inexistant »/i)).toBeInTheDocument();
    });
  });
});
