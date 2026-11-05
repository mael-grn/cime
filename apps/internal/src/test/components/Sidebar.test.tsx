import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { Sidebar } from '@/components/layout/Sidebar';
import type { UserDTO } from '@/models/User';

vi.mock('next/navigation', () => ({
  usePathname: () => '/secure',
}));

describe('Sidebar Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const mockUser: UserDTO = {
    id: 'usr-admin',
    email: 'maelgarnier5@gmail.com',
    firstName: 'Maël',
    lastName: 'Garnier',
    role: 'DIRECTOR',
    isAdmin: true,
    isActive: true,
    createdAt: '2026-01-01T10:00:00.000Z',
    lastLoginAt: '2026-01-02T15:00:00.000Z',
  };

  it('renders avatar with initials at the top and settings link at the bottom', () => {
    render(<Sidebar user={mockUser} />);

    // Floating sidebar layout without borders
    const aside = screen.getByRole('complementary', { name: 'Menu latéral' });
    expect(aside).toBeInTheDocument();
    expect(aside).toHaveClass('fixed');
    expect(aside).toHaveClass('top-4');
    expect(aside).toHaveClass('bottom-4');
    expect(aside).toHaveClass('left-4');
    expect(aside).toHaveClass('rounded-xl');
    expect(aside).not.toHaveClass('border-r');
    expect(aside).not.toHaveClass('border-trait');

    // Avatar button with initials (no star badge)
    const avatarBtn = screen.getByRole('button', { name: 'Profil de Maël Garnier' });
    expect(avatarBtn).toBeInTheDocument();
    expect(avatarBtn).toHaveTextContent('MG');
    expect(screen.queryByTitle('Administrateur')).not.toBeInTheDocument();
    expect(avatarBtn).not.toHaveTextContent('★');

    // Dashboard link
    const dashboardLink = screen.getByRole('link', { name: 'Tableau de bord' });
    expect(dashboardLink).toBeInTheDocument();
    expect(dashboardLink).toHaveAttribute('href', '/secure');

    // Eleves link
    const elevesLink = screen.getByRole('link', { name: 'Élèves' });
    expect(elevesLink).toBeInTheDocument();
    expect(elevesLink).toHaveAttribute('href', '/secure/eleves');

    // Parents link
    const parentsLink = screen.getByRole('link', { name: 'Parents' });
    expect(parentsLink).toBeInTheDocument();
    expect(parentsLink).toHaveAttribute('href', '/secure/parents');

    // Settings link
    const settingsLink = screen.getByRole('link', { name: 'Paramètres' });
    expect(settingsLink).toBeInTheDocument();
    expect(settingsLink).toHaveAttribute('href', '/secure/settings');
  });

  it('opens profile modal when clicking on the avatar button', async () => {
    render(<Sidebar user={mockUser} />);

    // Modal initially closed
    expect(screen.queryByRole('heading', { level: 2, name: 'Profil' })).not.toBeInTheDocument();

    // Click on avatar button
    const avatarBtn = screen.getByRole('button', { name: 'Profil de Maël Garnier' });
    fireEvent.click(avatarBtn);

    // Modal should now be open
    await waitFor(() => {
      expect(screen.getByRole('heading', { level: 2, name: 'Profil' })).toBeInTheDocument();
      expect(screen.getByLabelText('Email')).toHaveValue('maelgarnier5@gmail.com');
    });

    // Close modal
    const closeBtn = screen.getByRole('button', { name: 'Fermer' });
    fireEvent.click(closeBtn);

    await waitFor(() => {
      expect(screen.queryByRole('heading', { level: 2, name: 'Profil' })).not.toBeInTheDocument();
    });
  });
});
