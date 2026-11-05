import { describe, it, expect, beforeEach } from 'vitest';
import {
  getStoredTheme,
  applyTheme,
  THEME_STORAGE_KEY,
  getStoredAccent,
  applyAccent,
  ACCENT_STORAGE_KEY,
  DEFAULT_ACCENT,
  getStoredAnimations,
  applyAnimations,
  ANIMATIONS_STORAGE_KEY,
} from '@/utils/theme';

describe('theme utility', () => {
  beforeEach(() => {
    localStorage.clear();
    document.documentElement.removeAttribute('data-theme');
    document.documentElement.removeAttribute('data-accent');
  });

  it('defaults to system when no theme is stored', () => {
    expect(getStoredTheme()).toBe('system');
  });

  it('reads stored theme from localStorage', () => {
    localStorage.setItem(THEME_STORAGE_KEY, 'dark');
    expect(getStoredTheme()).toBe('dark');

    localStorage.setItem(THEME_STORAGE_KEY, 'light');
    expect(getStoredTheme()).toBe('light');
  });

  it('applies dark theme to document root and saves in storage', () => {
    applyTheme('dark');
    expect(document.documentElement.getAttribute('data-theme')).toBe('dark');
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('dark');
  });

  it('applies light theme to document root and saves in storage', () => {
    applyTheme('light');
    expect(document.documentElement.getAttribute('data-theme')).toBe('light');
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('light');
  });

  it('removes data-theme attribute when system theme is applied', () => {
    document.documentElement.setAttribute('data-theme', 'dark');
    applyTheme('system');
    expect(document.documentElement.getAttribute('data-theme')).toBeNull();
    expect(localStorage.getItem(THEME_STORAGE_KEY)).toBe('system');
  });

  it('defaults to lilas when no accent is stored', () => {
    expect(getStoredAccent()).toBe(DEFAULT_ACCENT);
  });

  it('reads stored accent from localStorage', () => {
    localStorage.setItem(ACCENT_STORAGE_KEY, 'menthe');
    expect(getStoredAccent()).toBe('menthe');

    localStorage.setItem(ACCENT_STORAGE_KEY, 'rose');
    expect(getStoredAccent()).toBe('rose');
  });

  it('applies accent to document root and saves in storage', () => {
    applyAccent('ciel');
    expect(document.documentElement.getAttribute('data-accent')).toBe('ciel');
    expect(localStorage.getItem(ACCENT_STORAGE_KEY)).toBe('ciel');
  });

  it('defaults to true when no animation preference is stored', () => {
    expect(getStoredAnimations()).toBe(true);
  });

  it('reads stored animation preference from localStorage', () => {
    localStorage.setItem(ANIMATIONS_STORAGE_KEY, 'false');
    expect(getStoredAnimations()).toBe(false);

    localStorage.setItem(ANIMATIONS_STORAGE_KEY, 'true');
    expect(getStoredAnimations()).toBe(true);
  });

  it('applies animations disabled by setting data-reduced-motion to true', () => {
    applyAnimations(false);
    expect(document.documentElement.getAttribute('data-reduced-motion')).toBe('true');
    expect(localStorage.getItem(ANIMATIONS_STORAGE_KEY)).toBe('false');

    applyAnimations(true);
    expect(document.documentElement.getAttribute('data-reduced-motion')).toBeNull();
    expect(localStorage.getItem(ANIMATIONS_STORAGE_KEY)).toBe('true');
  });
});
