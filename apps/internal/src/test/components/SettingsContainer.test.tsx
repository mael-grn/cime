import { describe, it, expect } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { SettingsContainer } from '@/components/settings/SettingsContainer';
import type { UserDTO } from '@/models/User';

const mockAdminUser: UserDTO = {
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

const mockTeacherUser: UserDTO = {
  id: 'usr-teacher',
  email: 'prof.dubois@ecole.fr',
  firstName: 'Marc',
  lastName: 'Dubois',
  role: 'TEACHER',
  isAdmin: false,
  isActive: true,
  createdAt: new Date().toISOString(),
  roleLabel: 'Enseignant',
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

describe('SettingsContainer Component', () => {
  it('renders page header and defaults to Application tab as the first displayed tab', () => {
    render(
      <SettingsContainer
        initialSchoolName="École Démo"
        initialMembers={mockMembers}
        currentUser={mockAdminUser}
      />
    );

    expect(screen.getByRole('heading', { name: 'Paramètres' })).toBeDefined();
    // Default active tab is Application
    expect(screen.getByRole('heading', { name: 'Thème' })).toBeDefined();
    expect(screen.getByRole('heading', { name: 'Animations' })).toBeDefined();
  });

  it('restricts non-admin users to only Application tab (Établissement and Données hidden)', () => {
    render(
      <SettingsContainer
        initialSchoolName="École Démo"
        initialMembers={[]}
        currentUser={mockTeacherUser}
      />
    );

    // Only Application tab is shown in the header
    expect(screen.getByRole('tab', { name: 'Application' })).toBeDefined();
    expect(screen.queryByRole('tab', { name: 'Établissement' })).toBeNull();
    expect(screen.queryByRole('tab', { name: 'Données' })).toBeNull();

    // Establishment content is not visible
    expect(screen.queryByText("Nom de l'établissement")).toBeNull();
    expect(screen.queryByText("Membres de l'établissement")).toBeNull();
  });

  it('allows administrator to switch between Application, Établissement, and Données tabs', async () => {
    render(
      <SettingsContainer
        initialSchoolName="École Démo"
        initialMembers={mockMembers}
        currentUser={mockAdminUser}
      />
    );

    // Initial state: Application tab
    expect(screen.getByRole('heading', { name: 'Thème' })).toBeDefined();

    // Switch to Établissement tab
    const etabTabBtn = screen.getByRole('tab', { name: 'Établissement' });
    fireEvent.click(etabTabBtn);

    expect(await screen.findByText("Nom de l'établissement")).toBeDefined();
    expect(await screen.findByText("Membres de l'établissement")).toBeDefined();

    // Switch to Données tab
    const dataTabBtn = screen.getByRole('tab', { name: 'Données' });
    fireEvent.click(dataTabBtn);

    expect(await screen.findByText('Base de données dédiée')).toBeDefined();
    expect(await screen.findByText('Architecture Single-Tenant')).toBeDefined();
  });
});
