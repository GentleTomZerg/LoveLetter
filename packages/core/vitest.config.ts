import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    include: ['test/**/*.test.ts'],
    environment: 'node',
    // The strong-brain ladders are deliberately heavy (thousands of searched
    // matches); bounding workers keeps the coordinator responsive and the
    // suite deterministic in wall time.
    poolOptions: {
      threads: { minThreads: 1, maxThreads: 2 },
    },
  },
});
