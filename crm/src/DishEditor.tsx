import type { SupabaseClient } from '@supabase/supabase-js';
import { useState, type FormEvent } from 'react';
import { photoUrl, rupees, toPaise, uploadPhoto, type Category, type Dish, type DishInput } from './menu';
import { ErrorText } from './ui';

type Props = {
  db: SupabaseClient;
  categories: Category[];
  dish: Dish | null; // null means a new dish
  defaultCategoryId: string;
  onSave: (input: DishInput) => Promise<boolean>;
  onDelete?: () => Promise<boolean>;
  onClose: () => void;
};

export function DishEditor({ db, categories, dish, defaultCategoryId, onSave, onDelete, onClose }: Props) {
  const [name, setName] = useState(dish?.name ?? '');
  const [categoryId, setCategoryId] = useState(dish?.category_id ?? defaultCategoryId);
  const [description, setDescription] = useState(dish?.description ?? '');
  const [price, setPrice] = useState(dish ? rupees(dish.price_paise) : '');
  const [isVeg, setIsVeg] = useState(dish?.is_veg ?? true);
  const [isSpecial, setIsSpecial] = useState(dish?.is_special ?? false);
  const [photoPath, setPhotoPath] = useState<string | null>(dish?.photo_path ?? null);
  const [uploading, setUploading] = useState(false);
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const pickPhoto = async (file: File) => {
    setUploading(true);
    setError('');
    try {
      setPhotoPath(await uploadPhoto(db, file));
    } catch {
      setError('That photo could not be added. Try a different one.');
    }
    setUploading(false);
  };

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    const paise = toPaise(price);
    if (paise === null) {
      setError('Enter the price in rupees, such as 120 or 99.50.');
      return;
    }
    setSaving(true);
    setError('');
    const ok = await onSave({
      category_id: categoryId,
      name: name.trim(),
      description: description.trim(),
      price_paise: paise,
      is_veg: isVeg,
      is_special: isSpecial,
      is_sold_out: dish?.is_sold_out ?? false,
      is_hidden: dish?.is_hidden ?? false,
      photo_path: photoPath,
    });
    setSaving(false);
    if (ok) onClose();
    else setError('Not saved. Check your connection and try again.');
  };

  const preview = photoUrl(db, photoPath);
  return (
    <div className="scrim" role="dialog" aria-modal="true" aria-label={dish ? 'Edit dish' : 'Add dish'}>
      <section className="sheet">
        <h2>{dish ? 'Edit dish' : 'Add dish'}</h2>
        <form onSubmit={submit}>
          <label>
            Name
            <input required maxLength={80} pattern=".*\S.*" value={name} onChange={(e) => setName(e.target.value)} />
          </label>
          <label>
            Category
            <select value={categoryId} required onChange={(e) => setCategoryId(e.target.value)}>
              {categories.map((c) => (
                <option key={c.id} value={c.id}>{c.name}</option>
              ))}
            </select>
          </label>
          <label>
            Price in rupees
            <input required inputMode="decimal" value={price} onChange={(e) => setPrice(e.target.value)} />
          </label>
          <label>
            Description
            <textarea rows={2} maxLength={300} value={description} onChange={(e) => setDescription(e.target.value)} />
          </label>
          <fieldset className="choices">
            <label className="row">
              <input type="checkbox" checked={isVeg} onChange={(e) => setIsVeg(e.target.checked)} />
              Vegetarian
            </label>
            <label className="row">
              <input type="checkbox" checked={isSpecial} onChange={(e) => setIsSpecial(e.target.checked)} />
              Today's special
            </label>
          </fieldset>
          <label>
            Photo
            <input
              type="file"
              accept="image/*"
              onChange={(e) => {
                const file = e.target.files?.[0];
                if (file) void pickPhoto(file);
              }}
            />
          </label>
          {uploading && <p role="status">Adding photo…</p>}
          {preview && !uploading && <img className="preview" src={preview} alt="" />}
          {error && <ErrorText>{error}</ErrorText>}
          <div className="actions">
            {dish && onDelete && (
              <button
                type="button"
                className="danger"
                disabled={saving || uploading}
                onClick={async () => {
                  if (!confirm(`Delete "${dish.name}" for good? Old orders keep its name. To take it off for a while, use Hide.`)) return;
                  setSaving(true);
                  if (await onDelete()) return onClose();
                  setSaving(false);
                  setError('Not deleted. Check your connection and try again.');
                }}
              >
                Delete
              </button>
            )}
            <span className="spacer" />
            <button type="button" className="quiet" onClick={onClose}>Cancel</button>
            <button disabled={saving || uploading}>{saving ? 'Saving…' : 'Save dish'}</button>
          </div>
        </form>
      </section>
    </div>
  );
}
