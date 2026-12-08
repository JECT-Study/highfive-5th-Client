/// <reference types="vitest/config" />

import react from '@vitejs/plugin-react';
import { defineConfig, loadEnv } from 'vite';
import { devMockApi } from './tools/devMockApi.ts';

const flavors = ['dev', 'prod'];

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), 'VITE_');
  if (!flavors.includes(env.VITE_FLAVOR)) {
    throw new Error(`VITE_FLAVOR must be one of ${flavors.join(', ')} (mode: ${mode})`);
  }
  if (!env.VITE_API_BASE_URL?.trim()) {
    throw new Error('VITE_API_BASE_URL must not be empty');
  }
  return {
    plugins: [react(), devMockApi()],
    // dev API는 CORS 헤더를 주지 않는다. `pnpm dev`에서는 같은 출처의 /api로 보내고 여기서 넘긴다 (env.ts)
    server: { proxy: { '/api': { target: env.VITE_API_BASE_URL, changeOrigin: true } } },
    test: { environment: 'jsdom' },
  };
});
