/**
 * Utilitaire client pour générer des miniatures ultra-légères (thumbnails)
 * directement sur le navigateur via HTML5 Canvas avant le rendu.
 * 
 * Évite le décodage et l'affichage en mémoire de photos brutes haute résolution (10-30 Mo),
 * prévenant tout lag ou gel du thread d'affichage.
 */

// Cache en mémoire des Data URLs miniatures pour chaque fichier
const thumbnailCache = new WeakMap<File, string>();

/**
 * Génère une miniature redimensionnée (par défaut 160x160 max, qualité WebP/JPEG 0.65).
 * Renvoie une Data URL optimisée représentant quelques dizaines de Ko maximum.
 */
export async function createThumbnailDataUrl(
  file: File,
  maxDimension = 160,
  quality = 0.65
): Promise<string> {
  if (thumbnailCache.has(file)) {
    return thumbnailCache.get(file)!;
  }

  // Pour les types non-images standard ou SVG
  if (!file.type.startsWith('image/')) {
    return '';
  }

  return new Promise((resolve) => {
    const objectUrl = URL.createObjectURL(file);
    const img = new Image();

    img.onload = () => {
      URL.revokeObjectURL(objectUrl);

      let width = img.naturalWidth || img.width;
      let height = img.naturalHeight || img.height;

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
      if (!ctx) {
        resolve(objectUrl);
        return;
      }

      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = 'medium';
      ctx.drawImage(img, 0, 0, width, height);

      // WebP avec repli JPEG
      let dataUrl: string;
      try {
        dataUrl = canvas.toDataURL('image/webp', quality);
      } catch {
        dataUrl = canvas.toDataURL('image/jpeg', quality);
      }

      thumbnailCache.set(file, dataUrl);
      resolve(dataUrl);
    };

    img.onerror = () => {
      URL.revokeObjectURL(objectUrl);
      resolve('');
    };

    img.src = objectUrl;
  });
}
