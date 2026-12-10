import { NextResponse, type NextRequest } from "next/server";
import { SESSION_COOKIE_NAME, verifySessionToken } from "./utils/auth";

/**
 * Proxy / Middleware Next.js pour le routage et le contrôle d'accès sécurisé.
 * Renommé selon la convention "proxy" pour Next.js.
 */
export async function proxy(request: NextRequest) {
  const { pathname } = request.nextUrl;
  const token = request.cookies.get(SESSION_COOKIE_NAME)?.value;
  const session = token ? await verifySessionToken(token) : null;
  const isAuthenticated = Boolean(session);

  // Si l'utilisateur est déjà authentifié et tente d'accéder à la connexion ou à la racine
  if (isAuthenticated && (pathname === "/login" || pathname === "/")) {
    return NextResponse.redirect(new URL("/secure", request.url));
  }

  // Protection de toutes les routes sous /secure
  if (!isAuthenticated && pathname.startsWith("/secure")) {
    return NextResponse.redirect(new URL("/login", request.url));
  }

  // Redirection de la racine pour les visiteurs non connectés
  if (!isAuthenticated && pathname === "/") {
    return NextResponse.redirect(new URL("/login", request.url));
  }

  return NextResponse.next();
}

export const config = {
  matcher: ["/", "/login", "/secure/:path*"],
};
