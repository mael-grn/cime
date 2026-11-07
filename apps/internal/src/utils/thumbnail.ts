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
 * Génère une miniature redimensionnée (160x160 max, qualité WebP/JPEG 0.65).
 * Utilise createImageBitmap (décodage multithread natif hors de l'UI) si disponible,
 * pour une fluidité 100% à 60 FPS sans aucun freeze sur le thread principal.
 */
export async function createThumbnailDataUrl(
  file: File,
  maxDimension = 160,
  quality = 0.65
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

  // Voie ultra-rapide et non-bloquante via createImageBitmap (Background worker thread du navigateur)
  if (typeof window !== 'undefined' && 'createImageBitmap' in window) {
    try {
      const bitmap = await createImageBitmap(file);
      let width = bitmap.width;
      let height = bitmap.height;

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
      const ctx = canvas.getContext('2d', { alpha: false });

      if (ctx) {
        ctx.drawImage(bitmap, 0, 0, width, height);
        bitmap.close();

        let dataUrl: string;
        try {
          dataUrl = canvas.toDataURL('image/webp', quality);
        } catch {
          dataUrl = canvas.toDataURL('image/jpeg', quality);
        }

        thumbnailCache.set(file, dataUrl);
        return dataUrl;
      }
      bitmap.close();
    } catch {
      // repli vers la méthode Image standard si échec
    }
  }

  return new Promise((resolve) => {
    const objectUrl = getImmediatePreviewUrl(file);
    const img = new Image();

    const timer = setTimeout(() => {
      resolve(objectUrl);
    }, 120);

    img.onload = () => {
      clearTimeout(timer);

      // Découper sur le prochain cycle de rendu
      requestAnimationFrame(() => {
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

        ctx.drawImage(img, 0, 0, width, height);

        let dataUrl: string;
        try {
          dataUrl = canvas.toDataURL('image/webp', quality);
        } catch {
          dataUrl = canvas.toDataURL('image/jpeg', quality);
        }

        thumbnailCache.set(file, dataUrl);
        resolve(dataUrl);
      });
    };

    img.onerror = () => {
      clearTimeout(timer);
      resolve(objectUrl);
    };

    img.src = objectUrl;
  });
}
