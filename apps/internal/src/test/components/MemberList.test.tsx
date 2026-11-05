import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { MemberList } from '@/components/settings/MemberList';
import type { UserDTO } from '@/models/User';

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
  {
    id: 'usr-2',
    email: 'admin.sophie@ecole.fr',
    firstName: 'Sophie',
    lastName: 'Martin',
    role: 'DIRECTOR',
    isAdmin: true,
    isActive: true,
    createdAt: new Date().toISOString(),
    roleLabel: 'Direction',
  },
];

describe('MemberList Component', () => {
  it('renders all members with their names, emails, and roles', () => {
    const handleSelect = vi.fn();
    render(<MemberList members={mockMembers} onSelectMember={handleSelect} />);

    expect(screen.getByText('Marc Dubois')).toBeDefined();
    expect(screen.getByText('marc.dubois@ecole.fr')).toBeDefined();
    expect(screen.getByText('Enseignant')).toBeDefined();

    expect(screen.getByText('Sophie Martin')).toBeDefined();
    expect(screen.getByText('admin.sophie@ecole.fr')).toBeDefined();
    expect(screen.getByText('Administrateur')).toBeDefined();
  });

  it('triggers onSelectMember when a member card is clicked', () => {
    const handleSelect = vi.fn();
    render(<MemberList members={mockMembers} onSelectMember={handleSelect} />);

    const memberBtn = screen.getByRole('button', { name: /Marc Dubois/i });
    fireEvent.click(memberBtn);

    expect(handleSelect).toHaveBeenCalledTimes(1);
    expect(handleSelect).toHaveBeenCalledWith(mockMembers[0]);
  });

  it('renders empty message when no members are provided', () => {
    render(<MemberList members={[]} onSelectMember={vi.fn()} />);
    expect(screen.getByText('Aucun membre trouvé.')).toBeDefined();
  });
});
