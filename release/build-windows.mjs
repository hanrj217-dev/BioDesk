import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { WINDOWS_APP_FILES, assertReleaseEntries } from './policy.mjs';

const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const source = path.join(repo, 'windows');
const version = JSON.parse(fs.readFileSync(path.join(source, 'package.json'), 'utf8')).version;
const destination = path.resolve(process.argv[2] || path.join(repo, 'dist', `windows-x64-${version}`));
const electronVersion = '44.13.3';
const zipDirectory = process.env.BIODESK_ELECTRON_ZIP_DIR;

if (fs.existsSync(destination)) throw new Error('Choose a new output folder.');
if (zipDirectory) {
  const archive = path.join(zipDirectory, `electron-v${electronVersion}-win32-x64.zip`);
  const hash = createHash('sha256');
  for await (const chunk of fs.createReadStream(archive)) hash.update(chunk);
  const expected = '0f3c0bc3c1b41eece303c88aa87755c7368b3394cba0d643079a45b4d5b23ced';
  if (hash.digest('hex') !== expected) throw new Error('Cached Electron runtime failed checksum verification.');
}

const require = createRequire(import.meta.url);
const { packager } = require('@electron/packager');
const stage = fs.mkdtempSync(path.join(os.tmpdir(), 'biodesk-win-'));
try {
  const appStage = path.join(stage, 'app');
  fs.mkdirSync(appStage);
  for (const entry of assertReleaseEntries(WINDOWS_APP_FILES)) {
    const sharedResource = ['resources/field-glossary.json', 'resources/digest-style-schema.json'].includes(entry);
    const from = sharedResource
      ? path.join(repo, 'macos', 'Sources', 'BioDesk', 'Resources', path.basename(entry))
      : path.join(source, entry);
    if (!fs.lstatSync(from).isFile()) throw new Error(`Missing or unsafe app file: ${entry}`);
    const to = path.join(appStage, entry);
    fs.mkdirSync(path.dirname(to), { recursive: true });
    fs.copyFileSync(from, to);
  }
  const [bundle] = await packager({
    dir: appStage, name: 'Paperase', executableName: 'Paperase', platform: 'win32', arch: 'x64',
    electronVersion, ...(zipDirectory && { electronZipDir: path.resolve(zipDirectory) }),
    asar: true, icon: path.join(repo, 'assets', 'Paperase.ico'), out: stage
  });
  for (const required of ['Paperase.exe', 'LICENSE', 'LICENSES.chromium.html', 'resources/app.asar']) {
    if (!fs.statSync(path.join(bundle, required)).isFile()) throw new Error(`Missing release file: ${required}`);
  }
  fs.mkdirSync(destination, { recursive: true });
  fs.cpSync(bundle, path.join(destination, 'Paperase'), { recursive: true });
  fs.copyFileSync(path.join(repo, 'release', 'START-HERE-Windows.txt'), path.join(destination, 'START-HERE-Windows.txt'));
  fs.writeFileSync(path.join(destination, 'BUILD-STATUS.txt'),
    `Paperase ${version} | Windows x64\nUnsigned preview. Verify on Windows 11 x64 before promoting to a stable release.\n`);
  console.log(`Built Windows package folder: ${destination}`);
} finally {
  fs.rmSync(stage, { force: true, recursive: true });
}
