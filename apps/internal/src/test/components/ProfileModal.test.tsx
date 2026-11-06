import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { ProfileModal } from '@/components/profile/ProfileModal';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { userService } from '@/services/UserService';
import { User, type UserDTO } from '@/models/User';

vi.mock('@/services/UserService', () => ({
  userService: {
    updateProfile: vi.fn(),
  },
}));

describe('ProfileModal Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const secretaryUser: UserDTO = {
    id: 'usr-secretary',
    email: 'secretaire@ecole.fr',
    firstName: 'Sophie',
    lastName: 'Martin',
    role: 'SECRETARY',
    roleLabel: 'Secrétaire',
    isAdmin: false,
    isActive: true,
    createdAt: '2026-01-01T10:00:00.000Z',
    lastLoginAt: '2026-01-02T15:00:00.000Z',
  };

  const cookAdminUser: UserDTO = {
    id: 'usr-cook-admin',
    email: 'chef@ecole.fr',
    firstName: 'Pierre',
    lastName: 'Gagnaire',
    role: 'COOK',
    roleLabel: 'Cuisinier',
    isAdmin: true, // Cuisinier avec titre d'administrateur
    isActive: true,
    createdAt: '2026-01-01T10:00:00.000Z',
    lastLoginAt: '2026-01-02T15:00:00.000Z',
  };

  it('renders read-only information for non-admin users', () => {
    const handleClose = vi.fn();
    render(<ProfileModal isOpen={true} onClose={handleClose} user={secretaryUser} />);

    // Displays role badge and standard title
    expect(screen.getByText('Secrétaire')).toBeInTheDocument();
    expect(screen.getByText('Utilisateur standard')).toBeInTheDocument();

    // Displays name and email as read-only text
    expect(screen.getByText('Sophie')).toBeInTheDocument();
    expect(screen.getByText('Martin')).toBeInTheDocument();
    expect(screen.getByText('secretaire@ecole.fr')).toBeInTheDocument();

    // Read-only disclaimer
    expect(
      screen.getByText(/Informations en lecture seule\. Seules les personnes disposant des droits Administrateur/i)
    ).toBeInTheDocument();

    // No submit button
    expect(screen.queryByRole('button', { name: 'Enregistrer' })).not.toBeInTheDocument();

    // Close button triggers onClose
    const closeBtn = screen.getByRole('button', { name: 'Fermer' });
    fireEvent.click(closeBtn);
    expect(handleClose).toHaveBeenCalledTimes(1);
  });

  it('renders editable form for admin users (regardless of school role) and allows updating', async () => {
    const handleClose = vi.fn();
    const handleUpdated = vi.fn();

    const updatedUserInstance = new User(
      'usr-cook-admin',
      'nouveau.chef@ecole.fr',
      'Pierre',
      'NouveauNom',
      'COOK',
      true, // isAdmin
      true, // isActive
      undefined,
      new Date('2026-01-02T15:00:00.000Z'),
      new Date('2026-01-01T10:00:00.000Z')
    );

    vi.mocked(userService.updateProfile).mockResolvedValueOnce(updatedUserInstance);

    render(
      <NotificationProvider>
        <ProfileModal
          isOpen={true}
          onClose={handleClose}
          user={cookAdminUser}
          onUserUpdated={handleUpdated}
        />
      </NotificationProvider>
    );

    // Displays role and admin badge
    expect(screen.getByText('Cuisinier')).toBeInTheDocument();
    expect(screen.getByText('Administrateur')).toBeInTheDocument();

    // Form inputs should be present
    const firstNameInput = screen.getByLabelText('Prénom') as HTMLInputElement;
    const lastNameInput = screen.getByLabelText('Nom') as HTMLInputElement;
    const emailInput = screen.getByLabelText('Email') as HTMLInputElement;
    const saveButton = screen.getByRole('button', { name: 'Enregistrer' });

    expect(firstNameInput.value).toBe('Pierre');
    expect(lastNameInput.value).toBe('Gagnaire');
    expect(emailInput.value).toBe('chef@ecole.fr');

    // Change inputs
    fireEvent.change(lastNameInput, { target: { value: 'NouveauNom' } });
    fireEvent.change(emailInput, { target: { value: 'nouveau.chef@ecole.fr' } });

    // Submit form
    fireEvent.click(saveButton);

    await waitFor(() => {
      expect(userService.updateProfile).toHaveBeenCalledWith({
        firstName: 'Pierre',
        lastName: 'NouveauNom',
        email: 'nouveau.chef@ecole.fr',
      });
      expect(handleUpdated).toHaveBeenCalledWith(updatedUserInstance.toDTO());
      expect(screen.getByRole('status')).toHaveTextContent('Profil mis à jour avec succès.');
    });
  });

  it('displays error message when updateProfile fails', async () => {
    vi.mocked(userService.updateProfile).mockRejectedValueOnce(
      new Error('Cette adresse email est déjà utilisée.')
    );

    render(
      <NotificationProvider>
        <ProfileModal isOpen={true} onClose={vi.fn()} user={cookAdminUser} />
      </NotificationProvider>
    );

    const saveButton = screen.getByRole('button', { name: 'Enregistrer' });
    fireEvent.click(saveButton);

    await waitFor(() => {
      expect(screen.getByRole('alert')).toHaveTextContent(
        'Cette adresse email est déjà utilisée.'
      );
    });
  });

  it('does not render when isOpen is false', () => {
    render(<ProfileModal isOpen={false} onClose={vi.fn()} user={secretaryUser} />);
    expect(screen.queryByText('Profil')).not.toBeInTheDocument();
  });
});
