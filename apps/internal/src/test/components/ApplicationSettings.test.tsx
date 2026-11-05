import { describe, it, expect, beforeEach } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { ApplicationSettings } from '@/components/settings/ApplicationSettings';
import { THEME_STORAGE_KEY, ACCENT_STORAGE_KEY } from '@/utils/theme';

describe('ApplicationSettings Component', () => {
  beforeEach(() => {
    localStorage.clear();
    document.documentElement.removeAttribute('data-theme');
    document.documentElement.removeAttribute('data-accent');
  });

  it('renders theme settings card with Clair, Sombre, and Système options', () => {
    render(<ApplicationSettings />);

    expect(screen.getByRole('heading', { name: 'Thème' })).toBeDefined();
    expect(screen.getByRole('radio', { name: /Clair/i })).toBeDefined();
    expect(screen.getByRole('radio', { name: /Sombre/i })).toBeDefined();
    expect(screen.getByRole('radio', { name: /Système/i })).toBeDefined();
  });

  it('renders all 6 Material Expressive accent color options', () => {
    render(<ApplicationSettings />);

    expect(screen.getByRole('radio', { name: /Couleur d'accent Lilas/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Menthe/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Pêche/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Citron/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Ciel/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Rose/i })).toBeInTheDocument();
  });

  it('switches accent color when clicking an accent color option', () => {
    render(<ApplicationSettings />);

    const mentheBtn = screen.getByRole('radio', { name: /Couleur d'accent Menthe/i });
    fireEvent.click(mentheBtn);

    expect(document.documentElement.getAttribute('data-accent')).toBe('menthe');
    expect(localStorage.getItem(ACCENT_STORAGE_KEY)).toBe('menthe');
    expect(screen.getByText(/Accent Menthe/i)).toBeInTheDocument();

    const roseBtn = screen.getByRole('radio', { name: /Couleur d'accent Rose/i });
    fireEvent.click(roseBtn);

    expect(document.documentElement.getAttribute('data-accent')).toBe('rose');
    expect(localStorage.getItem(ACCENT_STORAGE_KEY)).toBe('rose');
    expect(screen.getByText(/Accent Rose/i)).toBeInTheDocument();
  });

  it('switches to dark mode when clicking on Sombre radio button', () => {
    render(<ApplicationSettings />);

    const darkBtn = screen.getByRole('radio', { name: /Sombre/i });
    fireEvent.click(darkBtn);

    expect(document.documentElement.getAttribute('data-theme')).toBe('dark');
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('dark');
    expect(screen.getByText(/Mode sombre actif/i)).toBeDefined();
  });

  it('switches to light mode when clicking on Clair radio button', () => {
    render(<ApplicationSettings />);

    const lightBtn = screen.getByRole('radio', { name: /Clair/i });
    fireEvent.click(lightBtn);

    expect(document.documentElement.getAttribute('data-theme')).toBe('light');
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('light');
    expect(screen.getByText(/Mode clair actif/i)).toBeDefined();
  });

  it('toggles animations preference switch', () => {
    render(<ApplicationSettings />);

    const switchBtn = screen.getByRole('switch', {
      name: /Activer ou désactiver les animations/i,
    });
    expect(switchBtn.getAttribute('aria-checked')).toBe('true');

    fireEvent.click(switchBtn);
    expect(switchBtn.getAttribute('aria-checked')).toBe('false');

    fireEvent.click(switchBtn);
    expect(switchBtn.getAttribute('aria-checked')).toBe('true');
  });
});
