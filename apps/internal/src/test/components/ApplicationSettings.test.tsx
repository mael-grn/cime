import { describe, it, expect, beforeEach } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { ApplicationSettings } from '@/components/settings/ApplicationSettings';
import { THEME_STORAGE_KEY } from '@/utils/theme';

describe('ApplicationSettings Component', () => {
  beforeEach(() => {
    localStorage.clear();
    document.documentElement.removeAttribute('data-theme');
  });

  it('renders theme settings card with Clair, Sombre, and Système options', () => {
    render(<ApplicationSettings />);

    expect(screen.getByRole('heading', { name: 'Thème' })).toBeDefined();
    expect(screen.getByRole('radio', { name: /Clair/i })).toBeDefined();
    expect(screen.getByRole('radio', { name: /Sombre/i })).toBeDefined();
    expect(screen.getByRole('radio', { name: /Système/i })).toBeDefined();
  });

  it('switches to dark mode when clicking on Sombre radio button', () => {
    render(<ApplicationSettings />);

    const darkBtn = screen.getByRole('radio', { name: /Sombre/i });
    fireEvent.click(darkBtn);

    expect(document.documentElement.getAttribute('data-theme')).toBe('dark');
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('dark');
    expect(screen.getByText('Mode sombre actif')).toBeDefined();
  });

  it('switches to light mode when clicking on Clair radio button', () => {
    render(<ApplicationSettings />);

    const lightBtn = screen.getByRole('radio', { name: /Clair/i });
    fireEvent.click(lightBtn);

    expect(document.documentElement.getAttribute('data-theme')).toBe('light');
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('light');
    expect(screen.getByText('Mode clair actif')).toBeDefined();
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
