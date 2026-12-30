import '@fontsource-variable/anek-latin/standard.css';
import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { App } from './App';
import './styles.css';
import { supabase } from './supabase';

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App db={supabase} />
  </StrictMode>,
);
