import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import SecureDashboardPage, { generateMetadata } from '@/app/secure/page';
import { EstablishmentServerService } from '@/services/server/EstablishmentServerService';

vi.mock('@/services/server/EstablishmentServerService', () => ({
  EstablishmentServerService: {
    getName: vi.fn(),
  },
}));

describe('SecureDashboardPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('generates metadata with school name from establishment service', async () => {
    vi.mocked(EstablishmentServerService.getName).mockResolvedValue('École Sainte-Marie');

    const meta = await generateMetadata();
    expect(meta.title).toBe('Tableau de bord | École Sainte-Marie');
  });

  it('renders welcome banner with dynamic school name', async () => {
    vi.mocked(EstablishmentServerService.getName).mockResolvedValue('École Sainte-Marie');

    const Page = await SecureDashboardPage();
    render(Page);

    expect(screen.getByRole('heading', { level: 1, name: 'École Sainte-Marie' })).toBeInTheDocument();
    expect(screen.getByText('Espace de gestion')).toBeInTheDocument();
  });
});
