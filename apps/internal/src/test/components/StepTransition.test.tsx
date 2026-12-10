import { describe, it, expect } from 'vitest';
import { render, screen } from '@testing-library/react';
import { StepTransition } from '@/components/animations/StepTransition';

describe('StepTransition Component', () => {
  it('renders active step content', () => {
    render(
      <StepTransition stepKey={1} direction={1}>
        <div>Contenu étape 1</div>
      </StepTransition>
    );

    expect(screen.getByText('Contenu étape 1')).toBeInTheDocument();
  });

  it('updates content when stepKey changes', () => {
    const { rerender } = render(
      <StepTransition stepKey={1} direction={1}>
        <div>Contenu étape 1</div>
      </StepTransition>
    );

    expect(screen.getByText('Contenu étape 1')).toBeInTheDocument();

    rerender(
      <StepTransition stepKey={2} direction={1}>
        <div>Contenu étape 2</div>
      </StepTransition>
    );

    expect(screen.getByText('Contenu étape 2')).toBeInTheDocument();
  });

  it('renders with controlled height when height prop is provided', () => {
    const { container } = render(
      <StepTransition stepKey={1} direction={1} height={420}>
        <div>Contenu avec hauteur contrôlée</div>
      </StepTransition>
    );

    expect(screen.getByText('Contenu avec hauteur contrôlée')).toBeInTheDocument();
    // Container element rendered
    expect(container.firstChild).toBeInTheDocument();
  });
});
