#!/usr/bin/env node
// Ships a package's agent skill inside its npm tarball, at skills/<package name>/.
//
// The skill lives once, in the repository's skills/<package name>/ (the Claude Code marketplace
// and `npx skills add` read it from there). The package's `prepack` copies it in, and its
// `postpack` removes the copy, so the tarball carries the skill of that release.
//
//   node ../../scripts/pack-skill.mjs copy    # prepack, from the package's directory
//   node ../../scripts/pack-skill.mjs clean   # postpack
import { cpSync, existsSync, readFileSync, rmSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const packageDir = process.cwd();
const { name } = JSON.parse(readFileSync(path.join(packageDir, 'package.json'), 'utf8'));
const source = path.join(root, 'skills', name);
const target = path.join(packageDir, 'skills');

const command = process.argv[2];
if (command === 'copy') {
  if (!existsSync(path.join(source, 'SKILL.md'))) {
    console.error(`pack-skill: there is no ${path.relative(root, source)}/SKILL.md to ship in ${name}.`);
    process.exit(1);
  }
  rmSync(target, { recursive: true, force: true });
  cpSync(source, path.join(target, name), { recursive: true });
  // stderr: scripts/native-harness.js reads the tarball's name from `npm pack`'s stdout.
  console.error(`pack-skill: ${path.relative(root, source)} → ${path.relative(root, target)}/${name}`);
} else if (command === 'clean') {
  rmSync(target, { recursive: true, force: true });
} else {
  console.error('Usage: node scripts/pack-skill.mjs copy|clean (from a package directory)');
  process.exit(1);
}
