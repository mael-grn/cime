import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { render, screen, fireEvent, act } from '@testing-library/react';
import { FullscreenSuccessAnimation } from '@/components/students/FullscreenSuccessAnimation';

describe('FullscreenSuccessAnimation Component', () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('renders with backdrop and distinct card when open', () => {
    const { container } = render(
      <FullscreenSuccessAnimation
        isOpen={true}
        studentName="Lucas Bernard"
        onComplete={vi.fn()}
      />
    );

    // Backdrop present to isolate and distinguish from rest of app
    const backdrop = container.querySelector('[aria-hidden="true"]');
    expect(backdrop).toBeInTheDocument();
    expect(backdrop).toHaveClass('bg-encre');

    // Dialog card with confirmation
    expect(screen.getByRole('dialog', { name: "Confirmation d'inscription" })).toBeInTheDocument();
    expect(screen.getByText('Élève enregistré avec succès !')).toBeInTheDocument();
    expect(screen.getByText(/Lucas Bernard a été ajouté au registre scolaire/i)).toBeInTheDocument();
  });

  it('automatically triggers onComplete after shortened animation duration', () => {
    const handleComplete = vi.fn();
    render(
      <FullscreenSuccessAnimation
        isOpen={true}
        studentName="Lucas Bernard"
        onComplete={handleComplete}
      />
    );

    expect(handleComplete).not.toHaveBeenCalled();

    // Advance timers by 1300ms
    act(() => {
      vi.advanceTimersByTime(1300);
    });

    expect(handleComplete).toHaveBeenCalledTimes(1);
  });

  it('triggers onComplete immediately on click', () => {
    const handleComplete = vi.fn();
    render(
      <FullscreenSuccessAnimation
        isOpen={true}
        studentName="Lucas Bernard"
        onComplete={handleComplete}
      />
    );

    fireEvent.click(screen.getByRole('dialog', { name: "Confirmation d'inscription" }));
    expect(handleComplete).toHaveBeenCalledTimes(1);
  });

  it('does not render when isOpen is false', () => {
    render(
      <FullscreenSuccessAnimation
        isOpen={false}
        studentName="Lucas Bernard"
        onComplete={vi.fn()}
      />
    );

    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });
});
