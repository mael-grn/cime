import { redirect } from 'next/navigation';

interface ElevesRedirectProps {
  params: Promise<{ id: string }>;
}

export default async function ElevesRedirectPage({ params }: ElevesRedirectProps) {
  const { id } = await params;
  redirect(`/secure/eleves/${id}`);
}
