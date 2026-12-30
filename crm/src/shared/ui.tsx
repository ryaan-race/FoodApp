import type { ReactNode } from 'react';
import { foodArt } from './foodArt';

const PATHS = {
  menu: 'M4 9h16l-1.5 8a3 3 0 0 1-3 2.5h-7a3 3 0 0 1-3-2.5L4 9ZM2 9h20M9 5.5c0-1.5 1-1.5 1-3M14 5.5c0-1.5 1-1.5 1-3',
  cart: 'M7 8V6a5 5 0 0 1 10 0v2M4 8h16l-1 12H5L4 8Z',
  ticket: 'M6 3h12v18l-3-2-3 2-3-2-3 2V3ZM9 8h6M9 12h6',
  user: 'M8 8a4 4 0 1 0 8 0 4 4 0 1 0-8 0M4 21a8 8 0 0 1 16 0',
  lock: 'M7 11h10a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-6a2 2 0 0 1 2-2ZM8 11V7a4 4 0 0 1 8 0v4',
  phone: 'M5 3h4l2 5-2.5 1.5a11 11 0 0 0 6 6L16 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 5a2 2 0 0 1 2-2Z',
  chart: 'M4 20V10M10 20V4M16 20v-7M21 20H3',
  store: 'M4 10v10h16V10M2 10l2-6h16l2 6a3 3 0 0 1-5 1 3 3 0 0 1-5 0 3 3 0 0 1-5 0 3 3 0 0 1-5-1Z',
  team: 'M5.5 8a3.5 3.5 0 1 0 7 0 3.5 3.5 0 1 0-7 0M2 20a7 7 0 0 1 14 0M16 5a3.5 3.5 0 0 1 0 6.5M18 14a7 7 0 0 1 4 6',
  check: 'm5 13 4 4L19 7',
  sun: 'M8 12a4 4 0 1 0 8 0 4 4 0 1 0-8 0M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5 19 19M19 5l-1.5 1.5M6.5 17.5 5 19',
  moon: 'M20 14.5A8.5 8.5 0 1 1 9.5 4a7 7 0 0 0 10.5 10.5Z',
  bell: 'M6 16v-5a6 6 0 0 1 12 0v5l2 2H4l2-2ZM10 21h4',
  mute: 'M6 16v-5a6 6 0 0 1 12 0v5l2 2H4l2-2ZM10 21h4M3 3l18 18',
  warn: 'M12 3 2 20h20L12 3ZM12 10v4M12 17v.1',
  shop: 'M10 14 20 4M14 4h6v6M18 14v6H4V6h6',
  out: 'M10 4H5v16h5M15 8l4 4-4 4M19 12H9',
} as const;

export function Icon({ name, size = 22 }: { name: keyof typeof PATHS; size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d={PATHS[name]} />
    </svg>
  );
}

/** A dish's photo, or a drawing of it until the kitchen adds one. */
export function DishImage({ name, isVeg, photo, className = '' }: { name: string; isVeg: boolean; photo?: string | null; className?: string }) {
  return photo ? (
    <img className={`food photo ${className}`} src={photo} alt="" loading="lazy" />
  ) : (
    <img className={`food ${className}`} src={foodArt(name, isVeg)} alt="" />
  );
}

export function VegMark({ veg }: { veg: boolean }) {
  return <span className={`veg-mark ${veg ? '' : 'non'}`} role="img" aria-label={veg ? 'Veg' : 'Non-veg'} />;
}

export type FoodType = 'all' | 'veg' | 'non';
export const ofType = (type: FoodType, isVeg: boolean) => type === 'all' || (type === 'veg') === isVeg;

/** Chooses which part of the menu to show. */
export function FoodTypeSwitch({ value, onChange }: { value: FoodType; onChange: (next: FoodType) => void }) {
  const option = (type: FoodType, label: string) => (
    <button type="button" className={value === type ? 'on' : ''} aria-pressed={value === type} onClick={() => onChange(type)}>
      {type !== 'all' && <span className={`veg-mark ${type === 'veg' ? '' : 'non'}`} aria-hidden="true" />}
      {label}
    </button>
  );
  return (
    <div className="segment food-type" role="group" aria-label="Menu type">
      {option('all', 'All')}
      {option('veg', 'Veg')}
      {option('non', 'Non-veg')}
    </div>
  );
}

export function Switch({ on, label, disabled, onChange }: { on: boolean; label: string; disabled?: boolean; onChange: (next: boolean) => void }) {
  return <button type="button" role="switch" className="switch" aria-checked={on} aria-label={label} disabled={disabled} onClick={() => onChange(!on)} />;
}

export function Row({ children, className = '' }: { children: ReactNode; className?: string }) {
  return <div className={`row ${className}`}>{children}</div>;
}
