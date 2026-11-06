import { S3Client, PutObjectCommand, GetObjectCommand, DeleteObjectCommand } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';

/**
 * Service singleton encapsulant les interactions avec le stockage objet compatible S3 (MinIO ou Cloud).
 * Permet l'upload, la suppression, la génération d'URLs pré-signées sécurisées
 * et intègre l'extensibilité future pour les clés KMS (Server-Side Encryption KMS).
 */
export class S3StorageService {
  private static instance: S3StorageService;
  private readonly client: S3Client;
  private readonly bucket: string;

  private constructor() {
    this.bucket = process.env.S3_BUCKET || 'cime-storage';
    const endpoint = process.env.S3_ENDPOINT || 'http://localhost:9000';
    const region = process.env.S3_REGION || 'us-east-1';
    const accessKeyId = process.env.S3_ACCESS_KEY || process.env.MINIO_ROOT_USER || 'cime_minio_admin';
    const secretAccessKey = process.env.S3_SECRET_KEY || process.env.MINIO_ROOT_PASSWORD || 'cime_minio_password';
    const forcePathStyle = process.env.S3_FORCE_PATH_STYLE === 'true' || true;

    this.client = new S3Client({
      endpoint,
      region,
      credentials: {
        accessKeyId,
        secretAccessKey,
      },
      forcePathStyle,
    });
  }

  public static getInstance(): S3StorageService {
    if (!S3StorageService.instance) {
      S3StorageService.instance = new S3StorageService();
    }
    return S3StorageService.instance;
  }

  public getBucketName(): string {
    return this.bucket;
  }

  /**
   * Upload un buffer binaire dans le bucket S3/MinIO.
   * Prépare le terrain pour le futur chiffrement KMS via SSE-KMS / SSE-C.
   */
  public async uploadBuffer(params: {
    key: string;
    buffer: Buffer | Uint8Array;
    mimeType: string;
    kmsKeyId?: string;
  }): Promise<{ key: string; bucket: string }> {
    const putParams: any = {
      Bucket: this.bucket,
      Key: params.key,
      Body: params.buffer,
      ContentType: params.mimeType,
    };

    // Extension future KMS transparente
    if (params.kmsKeyId) {
      putParams.ServerSideEncryption = 'aws:kms';
      putParams.SSEKMSKeyId = params.kmsKeyId;
    }

    const command = new PutObjectCommand(putParams);
    await this.client.send(command);

    return {
      key: params.key,
      bucket: this.bucket,
    };
  }

  /**
   * Génère une URL de lecture pré-signée temporaire.
   * La validité par défaut est de 15 minutes (900 secondes).
   */
  public async getPresignedDownloadUrl(key: string, expiresInSeconds: number = 900): Promise<string> {
    const command = new GetObjectCommand({
      Bucket: this.bucket,
      Key: key,
    });

    return await getSignedUrl(this.client, command, { expiresIn: expiresInSeconds });
  }

  /**
   * Récupère le stream/buffer binaire direct d'un objet (utile pour proxyfication ou déchiffrement applicatif).
   */
  public async getObjectStream(key: string): Promise<{ stream: any; contentType: string; contentLength?: number }> {
    const command = new GetObjectCommand({
      Bucket: this.bucket,
      Key: key,
    });

    const response = await this.client.send(command);
    return {
      stream: response.Body,
      contentType: response.ContentType || 'application/octet-stream',
      contentLength: response.ContentLength,
    };
  }

  /**
   * Supprime un objet du stockage.
   */
  public async deleteObject(key: string): Promise<void> {
    const command = new DeleteObjectCommand({
      Bucket: this.bucket,
      Key: key,
    });

    await this.client.send(command);
  }
}

export const s3Storage = S3StorageService.getInstance();
