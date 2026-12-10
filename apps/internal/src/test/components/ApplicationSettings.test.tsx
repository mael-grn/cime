import { describe, it, expect, beforeEach } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { ApplicationSettings } from '@/components/settings/ApplicationSettings';
import { THEME_STORAGE_KEY, ACCENT_STORAGE_KEY, ANIMATIONS_STORAGE_KEY } from '@/utils/theme';
import { AnimationProvider } from '@/components/animations/AnimationProvider';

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

  it('renders all 6 Material Expressive accent color options without subtitles', () => {
    render(<ApplicationSettings />);

    expect(screen.getByRole('radio', { name: /Couleur d'accent Lilas/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Menthe/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Pêche/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Citron/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Ciel/i })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Couleur d'accent Rose/i })).toBeInTheDocument();

    // Vérifie que les sous-titres superflus ont bien été retirés
    expect(screen.queryByText(/Identité & institution/i)).toBeNull();
    expect(screen.queryByText(/Succès & progression/i)).toBeNull();
  });

  it('switches accent color and saves to localStorage and data-accent attribute', () => {
    render(<ApplicationSettings />);

    const mentheBtn = screen.getByRole('radio', { name: /Couleur d'accent Menthe/i });
    fireEvent.click(mentheBtn);

    expect(document.documentElement.getAttribute('data-accent')).toBe('menthe');
    expect(localStorage.getItem(ACCENT_STORAGE_KEY)).toBe('menthe');
    expect(mentheBtn.getAttribute('aria-checked')).toBe('true');
    expect(mentheBtn).toHaveClass('bg-menthe');

    const roseBtn = screen.getByRole('radio', { name: /Couleur d'accent Rose/i });
    fireEvent.click(roseBtn);

    expect(document.documentElement.getAttribute('data-accent')).toBe('rose');
    expect(localStorage.getItem(ACCENT_STORAGE_KEY)).toBe('rose');
    expect(roseBtn.getAttribute('aria-checked')).toBe('true');
    expect(roseBtn).toHaveClass('bg-rose');
  });

  it('applies bg-lilas background and persists in localStorage when Lilas accent is selected', () => {
    render(<ApplicationSettings />);

    const lilasBtn = screen.getByRole('radio', { name: /Couleur d'accent Lilas/i });
    fireEvent.click(lilasBtn);

    expect(document.documentElement.getAttribute('data-accent')).toBe('lilas');
    expect(localStorage.getItem(ACCENT_STORAGE_KEY)).toBe('lilas');
    expect(lilasBtn.getAttribute('aria-checked')).toBe('true');
    expect(lilasBtn).toHaveClass('bg-lilas');
    expect(lilasBtn).toHaveClass('text-sur-lilas');
  });

  it('switches to dark mode and saves to localStorage', () => {
    render(<ApplicationSettings />);

    const darkBtn = screen.getByRole('radio', { name: /Sombre/i });
    fireEvent.click(darkBtn);

    expect(document.documentElement.getAttribute('data-theme')).toBe('dark');
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('dark');
    expect(darkBtn.getAttribute('aria-checked')).toBe('true');
  });

  it('switches to light mode and saves to localStorage', () => {
    render(<ApplicationSettings />);

    const lightBtn = screen.getByRole('radio', { name: /Clair/i });
    fireEvent.click(lightBtn);

    expect(document.documentElement.getAttribute('data-theme')).toBe('light');
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('light');
    expect(lightBtn.getAttribute('aria-checked')).toBe('true');
  });

  it('toggles animations preference switch and saves to localStorage', () => {
    render(
      <AnimationProvider>
        <ApplicationSettings />
      </AnimationProvider>
    );

    const switchBtn = screen.getByRole('switch', {
      name: /Activer ou désactiver les animations/i,
    });
    expect(switchBtn.getAttribute('aria-checked')).toBe('true');

    fireEvent.click(switchBtn);
    expect(switchBtn.getAttribute('aria-checked')).toBe('false');
    expect(localStorage.getItem(ANIMATIONS_STORAGE_KEY)).toBe('false');
    expect(document.documentElement.getAttribute('data-reduced-motion')).toBe('true');

    fireEvent.click(switchBtn);
    expect(switchBtn.getAttribute('aria-checked')).toBe('true');
    expect(localStorage.getItem(ANIMATIONS_STORAGE_KEY)).toBe('true');
    expect(document.documentElement.getAttribute('data-reduced-motion')).toBeNull();
  });
});
