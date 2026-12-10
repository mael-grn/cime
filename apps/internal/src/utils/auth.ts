import { SignJWT } from "jose/jwt/sign";
import { jwtVerify } from "jose/jwt/verify";
import type { JWTPayload } from "jose";

export const SESSION_COOKIE_NAME = "cime_session";
const DEFAULT_SECRET = "cime-dev-super-secure-key-at-least-32-chars-long";

let cachedKey: CryptoKey | null = null;

async function getJwtSecretKey(): Promise<CryptoKey> {
  if (cachedKey) {
    return cachedKey;
  }
  const secret =
    process.env.AUTH_SECRET || process.env.JWT_SECRET || DEFAULT_SECRET;
  const encoded = new TextEncoder().encode(secret);

  cachedKey = await crypto.subtle.importKey(
    "raw",
    encoded,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"],
  );

  return cachedKey;
}

export interface SessionPayload extends JWTPayload {
  sub: string;
  email: string;
  role: string;
  droits?: boolean;
  isAdmin: boolean;
}

/**
 * Crée un token JWT signé avec l'algorithme HS256 via Web Crypto API.
 */
export async function createSessionToken(payload: {
  userId: string;
  email: string;
  role: string;
  droits?: boolean;
  isAdmin: boolean;
}): Promise<string> {
  const secretKey = await getJwtSecretKey();
  const userDroits = payload.droits !== undefined ? payload.droits : payload.isAdmin;
  return new SignJWT({
    email: payload.email,
    role: payload.role,
    droits: userDroits,
    isAdmin: userDroits,
  })
    .setProtectedHeader({ alg: "HS256" })
    .setSubject(payload.userId)
    .setIssuedAt()
    .setExpirationTime("7d")
    .sign(secretKey);
}

/**
 * Vérifie et décode un token de session JWT.
 */
export async function verifySessionToken(
  token: string,
): Promise<SessionPayload | null> {
  try {
    const secretKey = await getJwtSecretKey();
    const { payload } = await jwtVerify(token, secretKey, {
      algorithms: ["HS256"],
    });

    if (!payload.sub || typeof payload.email !== "string" || typeof payload.role !== "string") {
      return null;
    }

    return {
      ...payload,
      sub: payload.sub,
      email: payload.email,
      role: payload.role,
      isAdmin: Boolean(payload.isAdmin),
    };
  } catch {
    return null;
  }
}

/**
 * Configuration des cookies sécurisés httpOnly.
 */
export const SESSION_COOKIE_OPTIONS = {
  httpOnly: true,
  secure: process.env.NODE_ENV === "production",
  sameSite: "lax" as const,
  path: "/",
  maxAge: 7 * 24 * 60 * 60, // 7 jours en secondes
};
