import type { SupabaseClient } from '@supabase/supabase-js';

export type Category = {
  id: string;
  name: string;
  sort_order: number;
  is_hidden: boolean;
};

export type Dish = {
  id: string;
  category_id: string;
  name: string;
  description: string;
  price_paise: number;
  is_veg: boolean;
  is_special: boolean;
  is_sold_out: boolean;
  is_hidden: boolean;
  photo_path: string | null;
  sort_order: number;
};

export type DishInput = Omit<Dish, 'id' | 'sort_order'>;

/** Rupees as a whole or two-decimal string, e.g. "120" or "99.50". */
export function rupees(paise: number): string {
  const value = paise / 100;
  return Number.isInteger(value) ? String(value) : value.toFixed(2);
}

/** Rupees typed by a person to whole paise, or null when it is not a number. */
export function toPaise(text: string): number | null {
  const trimmed = text.trim();
  if (!/^\d+(\.\d{1,2})?$/.test(trimmed)) return null;
  return Math.round(Number(trimmed) * 100);
}

const PHOTO = 'menu';

export function photoUrl(db: SupabaseClient, path: string | null): string | null {
  return path ? db.storage.from(PHOTO).getPublicUrl(path).data.publicUrl : null;
}

/**
 * Shrinks an image to at most 1000px and re-encodes it as WebP, so photos
 * stay small on the free storage tier and load fast on the phone.
 */
export async function compressPhoto(file: File): Promise<Blob> {
  const bitmap = await createImageBitmap(file);
  const scale = Math.min(1, 1000 / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  canvas.getContext('2d')!.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/webp', 0.82));
  if (!blob) throw new Error('Could not process the image');
  return blob;
}

export async function uploadPhoto(db: SupabaseClient, file: File): Promise<string> {
  const blob = await compressPhoto(file);
  const path = `${crypto.randomUUID()}.webp`;
  const { error } = await db.storage.from(PHOTO).upload(path, blob, { contentType: 'image/webp' });
  if (error) throw error;
  return path;
}
