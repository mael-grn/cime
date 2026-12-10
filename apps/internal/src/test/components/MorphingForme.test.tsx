import { describe, it, expect } from 'vitest';
import { render } from '@testing-library/react';
import { MorphingForme } from '@/components/animations/MorphingForme';

describe('MorphingForme Component', () => {
  it('renders SVG shape with correct path', () => {
    const { container } = render(
      <MorphingForme nom="cookie9" className="size-16 fill-lilas" />
    );

    const svg = container.querySelector('svg');
    expect(svg).toBeInTheDocument();
    expect(svg).toHaveClass('fill-lilas');

    const path = container.querySelector('path');
    expect(path).toBeInTheDocument();
    expect(path?.getAttribute('d')).toContain('M');
  });

  it('renders continuous morphing suite of shapes', () => {
    const { container } = render(
      <MorphingForme
        suite={['cookie9', 'fleur', 'soleil']}
        dureeMorph={10}
        className="size-20 fill-peche"
      />
    );

    const svg = container.querySelector('svg');
    expect(svg).toBeInTheDocument();
    expect(svg).toHaveClass('fill-peche');
  });
});
