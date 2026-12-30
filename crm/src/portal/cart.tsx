import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import type { Dish } from './data';

export type CartLines = Record<string, number>; // dish id -> quantity
const KEY = 'hk_cart';

type CartCtx = {
  lines: CartLines;
  count: number;
  qty: (id: string) => number;
  add: (id: string) => void;
  dec: (id: string) => void;
  remove: (id: string) => void;
  clear: () => void;
  replace: (lines: CartLines) => void;
};

const Ctx = createContext<CartCtx | null>(null);

function load(): CartLines {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) ?? '{}') as unknown;
    if (raw && typeof raw === 'object') return raw as CartLines;
  } catch {
    // ignore a corrupt value
  }
  return {};
}

export function CartProvider({ children }: { children: ReactNode }) {
  const [lines, setLines] = useState<CartLines>(load);
  useEffect(() => {
    localStorage.setItem(KEY, JSON.stringify(lines));
  }, [lines]);

  const value = useMemo<CartCtx>(
    () => ({
      lines,
      count: Object.values(lines).reduce((a, b) => a + b, 0),
      qty: (id) => lines[id] ?? 0,
      add: (id) => setLines((l) => ({ ...l, [id]: Math.min((l[id] ?? 0) + 1, 50) })),
      dec: (id) =>
        setLines((l) => {
          const q = (l[id] ?? 0) - 1;
          const n = { ...l };
          if (q <= 0) delete n[id];
          else n[id] = q;
          return n;
        }),
      remove: (id) =>
        setLines((l) => {
          const n = { ...l };
          delete n[id];
          return n;
        }),
      clear: () => setLines({}),
      replace: (next) => setLines(next),
    }),
    [lines],
  );

  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export function useCart(): CartCtx {
  const c = useContext(Ctx);
  if (!c) throw new Error('useCart used outside CartProvider');
  return c;
}

/** Drops lines for dishes that have left the menu or sold out, against the live list. */
export function reconcile(lines: CartLines, dishes: Dish[]): CartLines {
  const ok = new Set(dishes.filter((d) => !d.is_hidden && !d.is_sold_out).map((d) => d.id));
  const next: CartLines = {};
  for (const [id, q] of Object.entries(lines)) if (ok.has(id)) next[id] = q;
  return next;
}
