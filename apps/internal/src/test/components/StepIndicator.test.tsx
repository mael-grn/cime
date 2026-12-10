import { describe, it, expect } from 'vitest';
import { render, screen } from '@testing-library/react';
import { StepIndicator } from '@/components/ui/StepIndicator';

describe('StepIndicator Component', () => {
  const steps = [
    { title: 'Identité' },
    { title: 'Responsables' },
    { title: 'Parenté' },
  ];

  it('renders progress bar with aria attributes and step badge', () => {
    render(
      <StepIndicator
        totalSteps={3}
        currentStep={2}
        steps={steps}
      />
    );

    // Progress bar accessible role
    const progressbar = screen.getByRole('progressbar');
    expect(progressbar).toBeInTheDocument();
    expect(progressbar).toHaveAttribute('aria-valuenow', '2');
    expect(progressbar).toHaveAttribute('aria-valuemin', '1');
    expect(progressbar).toHaveAttribute('aria-valuemax', '3');

    // Badge showing current step
    expect(screen.getByText('Étape 2 sur 3')).toBeInTheDocument();

    // Current step title
    expect(screen.getAllByText('Responsables').length).toBeGreaterThanOrEqual(1);
  });

  it('marks previous steps as completed and highlights current step', () => {
    const { container } = render(
      <StepIndicator
        totalSteps={3}
        currentStep={2}
        steps={steps}
        showLabels={true}
      />
    );

    // Step 1 is completed: check icon is rendered
    expect(container.querySelector('svg.lucide-check')).toBeInTheDocument();

    // Step 2 is active: rendered with number 2
    expect(screen.getByText('2')).toBeInTheDocument();

    // Step 3 is upcoming: rendered with number 3
    expect(screen.getByText('3')).toBeInTheDocument();
  });

  it('can hide badge or labels if requested', () => {
    render(
      <StepIndicator
        totalSteps={3}
        currentStep={1}
        steps={steps}
        showBadge={false}
        showLabels={false}
      />
    );

    expect(screen.queryByText('Étape 1 sur 3')).not.toBeInTheDocument();
    expect(screen.queryByText('Identité')).not.toBeInTheDocument();
    expect(screen.getByRole('progressbar')).toBeInTheDocument();
  });
});
