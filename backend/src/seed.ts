import { Database } from './common/database';
import { environment } from './common/env';

const db = new Database(environment());
async function seed() {
  await db.defaultSetting.createMany({
    skipDuplicates: true,
    data: [
      {
        key: 'categories',
        value: [
          'Food',
          'Groceries',
          'Transport',
          'Rent',
          'Utilities',
          'Shopping',
          'Education',
          'Entertainment',
          'Other',
        ],
      },
      {
        key: 'preferences',
        value: {
          language: 'English',
          cloudAI: false,
          conversationSync: false,
          memory: false,
          receiptUploads: false,
          notificationAmounts: false,
        },
      },
      { key: 'sync', value: { version: 1, pageSize: 100 } },
    ],
  });
}
seed()
  .catch(() => {
    console.error('Failed to initialize defaults');
    process.exitCode = 1;
  })
  .finally(() => db.$disconnect());
