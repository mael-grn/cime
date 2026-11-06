import { describe, it, expect, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import { AppShell } from '@/components/layout/AppShell';
import type { UserDTO } from '@/models/User';

let currentPathname = '/secure';
vi.mock('next/navigation', () => ({
  usePathname: () => currentPathname,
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

  it('renders floating sidebar and main content offset appropriately', () => {
    render(
      <AppShell user={mockUser}>
        <div>Contenu principal</div>
      </AppShell>
    );

    const sidebar = screen.getByRole('complementary', { name: 'Menu latéral' });
    expect(sidebar).toBeInTheDocument();
    expect(sidebar).toHaveClass('rounded-xl');
    expect(sidebar).not.toHaveClass('border-r');
    expect(sidebar).not.toHaveClass('border-trait');

    const wrapper = sidebar.parentElement;
    expect(wrapper).toHaveClass('fixed');
    expect(wrapper).toHaveClass('left-4');
    expect(wrapper).toHaveClass('top-4');
    expect(wrapper).toHaveClass('bottom-4');

    const main = screen.getByRole('main');
    expect(main).toBeInTheDocument();
    expect(main).toHaveClass('ml-28');
    expect(main).toHaveClass('md:ml-32');
    expect(screen.getByText('Contenu principal')).toBeInTheDocument();
  });

  it('hides sidebar on student detail page and expands main content to full width', () => {
    currentPathname = '/secure/eleves/s-1';

    render(
      <AppShell user={mockUser}>
        <div>Fiche élève</div>
      </AppShell>
    );

    expect(screen.queryByRole('complementary', { name: 'Menu latéral' })).not.toBeInTheDocument();
    const main = screen.getByRole('main');
    expect(main).toHaveClass('w-full');
    expect(main).not.toHaveClass('max-w-6xl');
    expect(screen.getByText('Fiche élève')).toBeInTheDocument();
  });
});
