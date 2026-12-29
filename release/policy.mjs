export const WINDOWS_APP_FILES = Object.freeze([
  'package.json', 'main.js', 'preload.js', 'core.js', 'engines.js', 'digest.js', 'digest-style.js', 'interests.js', 'reading.js', 'field-glossary.js',
  'renderer.js', 'index.html', 'style.css',
  'resources/digest-schema.json', 'resources/digest-instructions.txt', 'resources/field-glossary.json', 'resources/digest-style-schema.json'
]);

export function assertReleaseEntries(entries) {
  for (const entry of entries) {
    if (!WINDOWS_APP_FILES.includes(entry)) throw new Error(`Private or unapproved release entry: ${entry}`);
  }
  return entries;
}
