import { describe, it, expect, beforeEach } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { AnimationProvider, useAnimationConfig } from '@/components/animations/AnimationProvider';
import { ANIMATIONS_STORAGE_KEY } from '@/utils/theme';

function TestConsumer() {
  const { animationsEnabled, toggleAnimations, setAnimationsEnabled } = useAnimationConfig();
  return (
    <div>
      <span data-testid="status">{animationsEnabled ? 'enabled' : 'disabled'}</span>
      <button onClick={toggleAnimations}>Toggle</button>
      <button onClick={() => setAnimationsEnabled(false)}>Disable</button>
      <button onClick={() => setAnimationsEnabled(true)}>Enable</button>
    </div>
  );
}

describe('AnimationProvider Component', () => {
  beforeEach(() => {
    localStorage.clear();
    document.documentElement.removeAttribute('data-reduced-motion');
  });

  it('provides default enabled animation state and allows toggling', () => {
    render(
      <AnimationProvider>
        <TestConsumer />
      </AnimationProvider>
    );

    const status = screen.getByTestId('status');
    expect(status.textContent).toBe('enabled');

    fireEvent.click(screen.getByText('Toggle'));
    expect(status.textContent).toBe('disabled');
    expect(localStorage.getItem(ANIMATIONS_STORAGE_KEY)).toBe('false');
    expect(document.documentElement.getAttribute('data-reduced-motion')).toBe('true');

    fireEvent.click(screen.getByText('Toggle'));
    expect(status.textContent).toBe('enabled');
    expect(localStorage.getItem(ANIMATIONS_STORAGE_KEY)).toBe('true');
    expect(document.documentElement.getAttribute('data-reduced-motion')).toBeNull();
  });

  it('initializes with disabled state if stored in localStorage', () => {
    localStorage.setItem(ANIMATIONS_STORAGE_KEY, 'false');

    render(
      <AnimationProvider>
        <TestConsumer />
      </AnimationProvider>
    );

    const status = screen.getByTestId('status');
    expect(status.textContent).toBe('disabled');
    expect(document.documentElement.getAttribute('data-reduced-motion')).toBe('true');
  });
});
