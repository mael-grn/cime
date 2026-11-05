import { describe, it, expect, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import { AppShell } from '@/components/layout/AppShell';
import type { UserDTO } from '@/models/User';

vi.mock('next/navigation', () => ({
  usePathname: () => '/secure',
}));

describe('AppShell Component', () => {
  const mockUser: UserDTO = {
    id: 'usr-admin',
    email: 'admin@ecole.fr',
    firstName: 'Jean',
    lastName: 'Dupont',
    role: 'ADMIN',
    isAdmin: true,
    isActive: true,
    createdAt: '2026-01-01T10:00:00.000Z',
  };

  it('renders fixed sidebar and main content offset appropriately', () => {
    render(
      <AppShell user={mockUser}>
        <div>Contenu principal</div>
      </AppShell>
    );

    const sidebar = screen.getByRole('complementary', { name: 'Menu latéral' });
    expect(sidebar).toBeInTheDocument();
    expect(sidebar).toHaveClass('fixed');
    expect(sidebar).toHaveClass('left-0');
    expect(sidebar).toHaveClass('h-screen');

    const main = screen.getByRole('main');
    expect(main).toBeInTheDocument();
    expect(main).toHaveClass('ml-20');
    expect(main).toHaveClass('md:ml-24');
    expect(screen.getByText('Contenu principal')).toBeInTheDocument();
  });
});
