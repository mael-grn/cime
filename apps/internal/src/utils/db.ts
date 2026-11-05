import { Pool, type QueryResult, type QueryResultRow } from 'pg';

let poolInstance: Pool | null = null;

/**
 * Retourne l'instance du pool PostgreSQL.
 * Toutes les options de connexion (hôte, port, utilisateur, mot de passe, nom de base, URL)
 * sont paramétrables via les variables d'environnement avec les valeurs par défaut
 * correspondant au conteneur PostgreSQL du projet.
 */
export function getDbPool(): Pool {
  if (!poolInstance) {
    const host = process.env.DB_HOST || process.env.POSTGRES_HOST || 'cime-postgres';
    const port = Number(process.env.DB_PORT || process.env.POSTGRES_PORT || 5432);
    const user = process.env.DB_USER || process.env.POSTGRES_USER || 'cime_user';
    const password = process.env.DB_PASSWORD || process.env.POSTGRES_PASSWORD || 'cime_password';
    const database = process.env.DB_NAME || process.env.POSTGRES_DB || 'cime_db';

    let connectionString = process.env.DATABASE_URL;

    // Si DATABASE_URL n'est pas spécifié ou s'il pointe sur localhost alors qu'un DB_HOST spécifique est configuré
    if (!connectionString || (connectionString.includes('localhost') && host !== 'localhost')) {
      connectionString = `postgresql://${user}:${password}@${host}:${port}/${database}?schema=public`;
    }

    poolInstance = new Pool({
      connectionString,
      max: 10,
      idleTimeoutMillis: 30000,
      connectionTimeoutMillis: 5000,
    });
  }
  return poolInstance;
}

/**
 * Exécute une requête SQL strictement paramétrée pour prévenir les injections SQL.
 */
export async function query<T extends QueryResultRow = QueryResultRow>(
  text: string,
  params: unknown[] = []
): Promise<QueryResult<T>> {
  const pool = getDbPool();
  return pool.query<T>(text, params);
}
