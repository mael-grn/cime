/**
 * Utilitaire client pour générer des URLs d'affichage immédiates et miniatures optimisées.
 * 
 * 1. Renvoie immédiatement une URL d'aperçu native (URL.createObjectURL) pour zéro délai d'affichage.
 * 2. Génère une miniature redimensionnée (256x256 max) via Canvas en arrière-plan.
 */

const objectUrlCache = new WeakMap<File, string>();
const thumbnailCache = new WeakMap<File, string>();

/**
 * Renvoie une ObjectURL synchronisée immédiate (zéro attente).
 */
export function getImmediatePreviewUrl(file: File): string {
  if (objectUrlCache.has(file)) {
    return objectUrlCache.get(file)!;
  }
  const url = URL.createObjectURL(file);
  objectUrlCache.set(file, url);
  return url;
}

/**
 * Révocation de l'ObjectURL si nécessaire.
 */
export function revokePreviewUrl(file: File): void {
  if (objectUrlCache.has(file)) {
    try {
      URL.revokeObjectURL(objectUrlCache.get(file)!);
    } catch {
      // ignore
    }
    objectUrlCache.delete(file);
  }
}

/**
 * Génère une miniature redimensionnée (par défaut 256x256 max, qualité WebP/JPEG 0.70).
 */
export async function createThumbnailDataUrl(
  file: File,
  maxDimension = 256,
  quality = 0.7
): Promise<string> {
  if (thumbnailCache.has(file)) {
    return thumbnailCache.get(file)!;
  }

  if (!file.type.startsWith('image/')) {
    return getImmediatePreviewUrl(file);
  }

  // Environnement de test (jsdom / sans support Canvas complet)
  if (typeof document === 'undefined' || typeof document.createElement !== 'function') {
    return getImmediatePreviewUrl(file);
  }

  return new Promise((resolve) => {
    const objectUrl = getImmediatePreviewUrl(file);
    const img = new Image();

    // Timeout de sécurité si l'image ne déclenche pas onload (ex: mocks vitest / jsdom)
    const timer = setTimeout(() => {
      resolve(objectUrl);
    }, 120);

    img.onload = () => {
      clearTimeout(timer);

      // Laisser respirer l'event loop via requestAnimationFrame / setTimeout
      // pour que le navigateur puisse animer le loader à 60 FPS sans freeze
      setTimeout(() => {
        let width = img.naturalWidth || img.width || maxDimension;
        let height = img.naturalHeight || img.height || maxDimension;

        if (width > height) {
          if (width > maxDimension) {
            height = Math.round((height * maxDimension) / width);
            width = maxDimension;
          }
        } else {
          if (height > maxDimension) {
            width = Math.round((width * maxDimension) / height);
            height = maxDimension;
          }
        }

        const canvas = document.createElement('canvas');
        canvas.width = Math.max(1, width);
        canvas.height = Math.max(1, height);

        const ctx = canvas.getContext ? canvas.getContext('2d', { alpha: false }) : null;
        if (!ctx) {
          resolve(objectUrl);
          return;
        }

        ctx.imageSmoothingEnabled = true;
        ctx.imageSmoothingQuality = 'medium';
        ctx.drawImage(img, 0, 0, width, height);

        let dataUrl: string;
        try {
          dataUrl = canvas.toDataURL('image/webp', quality);
        } catch {
          dataUrl = canvas.toDataURL('image/jpeg', quality);
        }

        thumbnailCache.set(file, dataUrl);
        resolve(dataUrl);
      }, 0);
    };

    img.onerror = () => {
      clearTimeout(timer);
      resolve(objectUrl);
    };

    img.src = objectUrl;
  });
}
