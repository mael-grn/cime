import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import SecureDashboardPage, { generateMetadata } from '@/app/secure/page';
import { getSchoolName } from '@/utils/env';

vi.mock('@/utils/env', () => ({
  getSchoolName: vi.fn(),
}));

describe('SecureDashboardPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('generates metadata with school name from environment helper', async () => {
    vi.mocked(getSchoolName).mockReturnValue('École Sainte-Marie');

    const meta = await generateMetadata();
    expect(meta.title).toBe('Tableau de bord | École Sainte-Marie');
  });

  it('renders welcome banner with dynamic school name from environment', async () => {
    vi.mocked(getSchoolName).mockReturnValue('École Sainte-Marie');

    const Page = await SecureDashboardPage();
    render(Page);

    expect(screen.getByRole('heading', { level: 1, name: 'École Sainte-Marie' })).toBeInTheDocument();
    expect(screen.getByText('Espace de gestion')).toBeInTheDocument();
  });
});
