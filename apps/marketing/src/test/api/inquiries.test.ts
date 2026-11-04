import { describe, it, expect } from 'vitest';
import { POST, GET } from '@/app/api/inquiries/route';

describe('API Route /api/inquiries', () => {
  it('creates an inquiry with valid payload (HTTP 201)', async () => {
    const payload = {
      fullName: 'Jean Dupont',
      email: 'jean.dupont@test.fr',
      phone: '+33612345678',
      program: 'Informatique & IA',
      message: 'Demande d’admission en première année.',
    };

    const request = new Request('http://localhost:3000/api/inquiries', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });

    const response = await POST(request);
    expect(response.status).toBe(201);

    const json = (await response.json()) as { success: boolean; data: { fullName: string; email: string } };
    expect(json.success).toBe(true);
    expect(json.data.fullName).toBe('Jean Dupont');
    expect(json.data.email).toBe('jean.dupont@test.fr');
  });

  it('rejects an invalid payload missing required fields (HTTP 400)', async () => {
    const invalidPayload = {
      fullName: 'J', // trop court
      email: 'bad-email',
    };

    const request = new Request('http://localhost:3000/api/inquiries', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(invalidPayload),
    });

    const response = await POST(request);
    expect(response.status).toBe(400);

    const json = (await response.json()) as { success: boolean; errors: string[] };
    expect(json.success).toBe(false);
    expect(json.errors.length).toBeGreaterThan(0);
  });

  it('retrieves the list of inquiries (HTTP 200)', async () => {
    const response = await GET();
    expect(response.status).toBe(200);

    const json = (await response.json()) as { success: boolean; data: unknown[] };
    expect(json.success).toBe(true);
    expect(Array.isArray(json.data)).toBe(true);
  });
});
