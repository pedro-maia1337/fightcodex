// @ts-check
import { defineConfig } from 'astro/config';
import tailwindcss from '@tailwindcss/vite';

// Saída estática: sobe direto no Vercel ou no Cloudflare Pages (pasta dist/).
export default defineConfig({
  site: 'https://fightcodex.example',
  output: 'static',
  devToolbar: { enabled: false },
  vite: { plugins: [tailwindcss()] },
});
