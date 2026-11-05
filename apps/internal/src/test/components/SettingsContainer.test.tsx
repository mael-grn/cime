import { describe, it, expect } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { SettingsContainer } from '@/components/settings/SettingsContainer';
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

describe('SettingsContainer Component', () => {
  it('renders page header and defaults to Établissement tab', () => {
    render(
      <SettingsContainer
        initialSchoolName="École Démo"
        initialMembers={mockMembers}
        currentUser={mockCurrentUser}
      />
    );

    expect(screen.getByRole('heading', { name: 'Paramètres' })).toBeDefined();
    expect(screen.getByText("Nom de l'établissement")).toBeDefined();
    expect(screen.getByText("Membres de l'établissement")).toBeDefined();
  });

  it('switches to Application tab when clicking on Application tab button', async () => {
    render(
      <SettingsContainer
        initialSchoolName="École Démo"
        initialMembers={mockMembers}
        currentUser={mockCurrentUser}
      />
    );

    const appTabBtn = screen.getByRole('tab', { name: 'Application' });
    fireEvent.click(appTabBtn);

    expect(await screen.findByText('Interface & Thème')).toBeDefined();
    expect(await screen.findByText('Sécurité des sessions')).toBeDefined();
  });

  it('switches to Données tab when clicking on Données tab button', async () => {
    render(
      <SettingsContainer
        initialSchoolName="École Démo"
        initialMembers={mockMembers}
        currentUser={mockCurrentUser}
      />
    );

    const dataTabBtn = screen.getByRole('tab', { name: 'Données' });
    fireEvent.click(dataTabBtn);

    expect(await screen.findByText('Base de données dédiée')).toBeDefined();
    expect(await screen.findByText('Architecture Single-Tenant')).toBeDefined();
    expect(await screen.findByText('Conformité schéma 3FN')).toBeDefined();
  });
});
