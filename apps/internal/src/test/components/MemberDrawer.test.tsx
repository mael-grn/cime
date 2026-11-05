import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { MemberDrawer } from '@/components/settings/MemberDrawer';
import { userService } from '@/services/UserService';
import { User, type UserDTO } from '@/models/User';

const mockMember: UserDTO = {
  id: 'usr-1',
  email: 'marc.dubois@ecole.fr',
  firstName: 'Marc',
  lastName: 'Dubois',
  role: 'TEACHER',
  isAdmin: false,
  isActive: true,
  createdAt: new Date().toISOString(),
  roleLabel: 'Enseignant',
};

describe('MemberDrawer Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.spyOn(userService, 'getRoles').mockResolvedValue([
      { id: 'TEACHER', label: 'Enseignant', description: null },
      { id: 'COOK', label: 'Cuisinier', description: null },
      { id: 'DIRECTOR', label: 'Direction', description: null },
    ]);
  });

  it('renders form populated with member attributes', async () => {
    render(
      <MemberDrawer
        isOpen={true}
        onClose={vi.fn()}
        member={mockMember}
        onMemberUpdated={vi.fn()}
      />
    );

    expect(screen.getByLabelText("Rôle métier dans l'établissement *")).toBeDefined();
    expect(screen.getByLabelText("Droits d'administrateur")).toBeDefined();
    expect(screen.getByLabelText('Prénom *')).toHaveProperty('value', 'Marc');
    expect(screen.getByLabelText('Nom *')).toHaveProperty('value', 'Dubois');
    expect(screen.getByLabelText('Email *')).toHaveProperty('value', 'marc.dubois@ecole.fr');
  });

  it('submits updated member info including isAdmin toggle', async () => {
    const handleUpdated = vi.fn();
    const handleClose = vi.fn();

    const updatedUserInstance = User.fromDTO({
      ...mockMember,
      role: 'COOK',
      isAdmin: true,
      roleLabel: 'Cuisinier',
    });

    vi.spyOn(userService, 'updateUser').mockResolvedValueOnce(updatedUserInstance);

    render(
      <MemberDrawer
        isOpen={true}
        onClose={handleClose}
        member={mockMember}
        onMemberUpdated={handleUpdated}
      />
    );

    // Toggle admin
    const adminCheckbox = screen.getByLabelText("Droits d'administrateur");
    fireEvent.click(adminCheckbox);

    // Change role
    const roleSelect = screen.getByLabelText("Rôle métier dans l'établissement *");
    fireEvent.change(roleSelect, { target: { value: 'COOK' } });

    // Submit form
    const submitBtn = screen.getByRole('button', { name: 'Enregistrer' });
    fireEvent.click(submitBtn);

    await waitFor(() => {
      expect(userService.updateUser).toHaveBeenCalledWith(
        'usr-1',
        expect.objectContaining({
          role: 'COOK',
          isAdmin: true,
        })
      );
    });

    await waitFor(() => {
      expect(handleUpdated).toHaveBeenCalledWith(
        expect.objectContaining({
          id: 'usr-1',
          role: 'COOK',
          isAdmin: true,
        })
      );
    });
  });
});
