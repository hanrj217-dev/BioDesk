import test from 'node:test';
import assert from 'node:assert/strict';
const { assertReleaseEntries = entries => entries } = await import('./policy.mjs').catch(() => ({}));

test('release gate refuses private archive content', () => {
  assert.throws(() => assertReleaseEntries(['main.js', 'Resources/Archive/2026-09-09.json']), /private|unapproved/i);
});

test('release gate accepts only explicitly approved application files', () => {
  const expected = ['main.js', 'resources/digest-schema.json', 'field-glossary.js', 'resources/field-glossary.json', 'digest-style.js', 'resources/digest-style-schema.json'];
  assert.deepEqual(assertReleaseEntries(expected), expected);
  for (const file of ['auth.json', 'conversations/a.json', 'runs/answer.txt', '.env', '../main.js', '/main.js', 'historical-papers.json']) {
    assert.throws(() => assertReleaseEntries([file]), /private|unapproved/i);
  }
});
