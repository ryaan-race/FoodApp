import type { ReactNode } from 'react';

export function Card({ title, children }: { title: string; children: ReactNode }) {
  return (
    <main className="center">
      <section className="card">
        <img src="/icon.svg" alt="" width="48" height="48" />
        <h1>{title}</h1>
        {children}
      </section>
    </main>
  );
}

export function ErrorText({ children }: { children: ReactNode }) {
  return <p className="error" role="alert">{children}</p>;
}
