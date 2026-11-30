#!/usr/bin/env node
// Checks the agent skills in skills/, so a skill can't silently rot when the code moves on.
//
// - Each skill is valid per the Agent Skills spec (https://agentskills.io/specification): the
//   frontmatter has only the spec's fields, `name` is the folder's name, and `name`,
//   `description` and `compatibility` keep to their limits. SKILL.md stays under 500 lines.
// - Every relative link (and its #anchor) resolves inside the skill's folder, and every file in
//   the folder is reachable from SKILL.md. Links to mapforge.dev and to this repository's files
//   point at pages and files that exist.
// - The code names the API that exists: imports from expo-arcgis / expo-arcgis-toolkit, the
//   components and their props, the members of the namespaces (`geometryEngine.buffer`) and the
//   hooks, in code blocks and in inline code like `<Map portalItem>`. The packages' exports and
//   prop types come from their TypeScript source.
// - The Claude Code marketplace (.claude-plugin/marketplace.json) has one plugin per skill, and
//   each package ships its skill (`files` and the prepack / postpack of scripts/pack-skill.mjs).
//   With --pack, `npm pack --dry-run` proves the skill is in each tarball.
//
//   node scripts/check-skills.mjs [--pack]
import { execFileSync } from 'node:child_process';
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const require = createRequire(path.join(root, 'package.json'));
const ts = require('typescript');
const YAML = require('yaml');
const { sampleName } = await import(path.join(root, 'docs/scripts/sample-name.mjs'));

/** The packages, each with its skill at skills/<name>/ and its API reference at mapforge.dev/<api>/. */
const PACKAGES = [
  { name: 'expo-arcgis', dir: 'packages/expo-arcgis', api: 'api' },
  { name: 'expo-arcgis-toolkit', dir: 'packages/expo-arcgis-toolkit', api: 'api-toolkit' },
];
const SKILLS_DIR = path.join(root, 'skills');
const SITE_DOCS = path.join(root, 'docs/src/content/docs');
const SITE_PUBLIC = path.join(root, 'docs/public');
const REPO_URL = /^https:\/\/github\.com\/alex-krassavin\/expo-arcgis\/(?:blob|tree)\/main\/([^?#]+)/;

// The spec's limits and fields.
const SPEC_FIELDS = new Set(['name', 'description', 'license', 'compatibility', 'metadata', 'allowed-tools']);
const NAME = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const MAX_NAME = 64;
const MAX_DESCRIPTION = 1024;
const MAX_COMPATIBILITY = 500;
const MAX_LINES = 500;
const MAX_TOKENS = 5000; // the spec's recommendation for the body: a warning, roughly 4 chars a token
// The Claude API rejects XML tags in `name` and `description`.
const XML_TAG = /<\/?[A-Za-z][^>]*>/;

// Components a snippet may use without importing them: React's, React Native's and Expo Router's.
const EXTERNAL_COMPONENTS = new Set([
  'Fragment', 'Suspense', 'StrictMode', 'View', 'Text', 'Image', 'ImageBackground', 'ScrollView',
  'FlatList', 'SectionList', 'Pressable', 'TouchableOpacity', 'TouchableHighlight',
  'TouchableWithoutFeedback', 'Button', 'TextInput', 'Switch', 'Modal', 'ActivityIndicator',
  'SafeAreaView', 'KeyboardAvoidingView', 'StatusBar', 'RefreshControl', 'Stack', 'Tabs', 'Slot',
  'Link', 'Redirect',
]);
const REACT_HOOKS = new Set([
  'useState', 'useEffect', 'useLayoutEffect', 'useInsertionEffect', 'useRef', 'useMemo',
  'useCallback', 'useContext', 'useReducer', 'useId', 'useTransition', 'useDeferredValue',
  'useImperativeHandle', 'useSyncExternalStore', 'useActionState', 'useOptimistic', 'use',
]);
// Hooks named like ours must be ours: a renamed hook fails here. Other libraries' hooks pass.
const OUR_HOOK = /^use(?:Map|Scene|Geo|Graphics|Layer|Feature|Arcgis|ArcGIS|Toolkit|Analysis|Utility|Authenticator)/;
const CODE_LANGS = new Set(['ts', 'tsx', 'js', 'jsx', 'typescript', 'javascript']);
// The kinds of pages starlight-typedoc generates under /api/ and /api-toolkit/.
const API_KINDS = new Set(['functions', 'variables', 'type-aliases', 'interfaces', 'classes', 'enumerations', 'namespaces']);

const errors = [];
const warnings = [];
const rel = (file) => path.relative(root, file);
const error = (file, line, message) => errors.push({ file: rel(file), line, message });
const warn = (file, line, message) => warnings.push({ file: rel(file), line, message });

// ---------------------------------------------------------------------------------------------
// The packages' API, from their TypeScript source.

function loadApi() {
  const configPath = path.join(root, 'packages/expo-arcgis-toolkit/tsconfig.json');
  const { config } = ts.readConfigFile(configPath, ts.sys.readFile);
  const { options } = ts.parseJsonConfigFileContent(config, ts.sys, path.dirname(configPath));
  delete options.rootDir;
  delete options.outDir;
  const entries = PACKAGES.map((pkg) => path.join(root, pkg.dir, 'src/index.ts'));
  const program = ts.createProgram(entries, { ...options, noEmit: true });
  const checker = program.getTypeChecker();

  const propNames = (type) => {
    const names = new Set();
    for (const part of type.isUnion() ? type.types : [type]) {
      const apparent = checker.getApparentType(part);
      if (apparent.flags & (ts.TypeFlags.Any | ts.TypeFlags.Unknown)) return null;
      if (checker.getIndexInfosOfType(apparent).length > 0) return null;
      for (const prop of checker.getPropertiesOfType(apparent)) names.add(prop.name);
    }
    return names;
  };

  for (const [index, pkg] of PACKAGES.entries()) {
    const source = program.getSourceFile(entries[index]);
    const moduleSymbol = checker.getSymbolAtLocation(source);
    pkg.exports = new Map();
    for (const symbol of checker.getExportsOfModule(moduleSymbol)) {
      const target = symbol.flags & ts.SymbolFlags.Alias ? checker.getAliasedSymbol(symbol) : symbol;
      const entry = { name: symbol.name, value: Boolean(target.flags & ts.SymbolFlags.Value) };
      if (entry.value) {
        const type = checker.getTypeOfSymbolAtLocation(target, target.valueDeclaration ?? source);
        const calls = type.getCallSignatures();
        if (calls.length > 0) {
          // A component (or a function): its props are the first parameter's properties.
          entry.props = new Set();
          for (const call of calls) {
            const [props] = call.getParameters();
            if (!props) continue;
            const names = propNames(checker.getTypeOfSymbolAtLocation(props, source));
            if (names === null) {
              entry.props = null;
              break;
            }
            for (const name of names) entry.props.add(name);
          }
        } else {
          // A namespace-like object (geometryEngine, offline…): its members.
          entry.members = new Set(checker.getPropertiesOfType(type).map((prop) => prop.name));
        }
      }
      pkg.exports.set(symbol.name, entry);
    }
    pkg.exportsLower = new Set([...pkg.exports.keys()].map((name) => name.toLowerCase()));
  }
}

const packageNamed = new Map(PACKAGES.map((pkg) => [pkg.name, pkg]));
/** An export of either package (the core's first), as `{ pkg, entry }`. */
function lookup(name) {
  for (const pkg of PACKAGES) {
    const entry = pkg.exports.get(name);
    if (entry) return { pkg, entry };
  }
  return null;
}

// ---------------------------------------------------------------------------------------------
// Markdown: code blocks, inline code, links and headings.

function parseMarkdown(text) {
  const lines = text.split('\n');
  const fences = [];
  const prose = []; // { line, text } outside code blocks
  let fence = null;
  for (const [index, line] of lines.entries()) {
    const marker = /^\s*(`{3,}|~{3,})\s*([\w-]*)/.exec(line);
    if (fence) {
      if (marker && marker[1][0] === fence.char && marker[1].length >= fence.length && !marker[2]) {
        fences.push(fence);
        fence = null;
      } else {
        fence.code.push(line);
      }
    } else if (marker) {
      fence = { char: marker[1][0], length: marker[1].length, lang: marker[2].toLowerCase(), line: index + 1, code: [] };
    } else {
      prose.push({ line: index + 1, text: line });
    }
  }
  if (fence) fences.push(fence);

  // Paragraphs: an inline code span may wrap onto the next line (CommonMark), so backticks pair
  // up within a paragraph, never across a code block or a blank line.
  const paragraphs = [];
  for (const entry of prose) {
    const last = paragraphs.at(-1);
    if (entry.text.trim() === '') continue;
    if (last && last.end === entry.line - 1) {
      last.text += `\n${entry.text}`;
      last.end = entry.line;
    } else {
      paragraphs.push({ start: entry.line, end: entry.line, text: entry.text });
    }
  }

  const inline = [];
  const links = [];
  const headings = [];
  for (const { start, text: content } of paragraphs) {
    const lineAt = (index) => start + (content.slice(0, index).match(/\n/g)?.length ?? 0);
    for (const line of content.split('\n')) {
      const heading = /^ {0,3}#{1,6}\s+(.*?)\s*#*\s*$/.exec(line);
      if (heading) headings.push(heading[1]);
    }
    let stripped = content;
    for (const match of content.matchAll(/(`+)(?!`)([\s\S]*?[^`])\1(?!`)/g)) {
      inline.push({ line: lineAt(match.index), code: match[2].replace(/\s*\n\s*/g, ' ').trim() });
      stripped = stripped.slice(0, match.index) + match[0].replace(/[^\n]/g, ' ') + stripped.slice(match.index + match[0].length);
    }
    for (const match of stripped.matchAll(/!?\[[^\]]*\]\(\s*<?([^)\s>]+)>?(?:\s+["'(][^)]*)?\)/g)) {
      links.push({ line: lineAt(match.index), target: match[1] });
    }
    for (const match of stripped.matchAll(/^\s*\[[^\]]+\]:\s*<?(\S+?)>?(?:\s|$)/gm)) {
      links.push({ line: lineAt(match.index), target: match[1] });
    }
    for (const match of stripped.matchAll(/<(https?:\/\/[^>\s]+)>/g)) {
      links.push({ line: lineAt(match.index), target: match[1] });
    }
    for (const match of stripped.matchAll(/(?<![(<\w])(https?:\/\/[^\s)<>\]]+)/g)) {
      links.push({ line: lineAt(match.index), target: match[1].replace(/[.,;:]+$/, '') });
    }
  }
  return { lines, fences, inline, links, headings };
}

/** GitHub's (and Starlight's) heading anchors. */
function anchors(headings) {
  const seen = new Map();
  const result = new Set();
  for (const heading of headings) {
    const text = heading
      .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
      .replace(/`/g, '');
    let slug = text.trim().toLowerCase().replace(/[^\p{L}\p{N}\s_-]/gu, '').replace(/\s/g, '-');
    const count = seen.get(slug) ?? 0;
    seen.set(slug, count + 1);
    if (count > 0) slug = `${slug}-${count}`;
    result.add(slug);
  }
  return result;
}

const anchorCache = new Map();
function anchorsOf(file) {
  if (!anchorCache.has(file)) anchorCache.set(file, anchors(parseMarkdown(readFileSync(file, 'utf8')).headings));
  return anchorCache.get(file);
}

// ---------------------------------------------------------------------------------------------
// Links to mapforge.dev and to the repository.

let samples;
function checkSiteUrl(url) {
  const parsed = new URL(url);
  const page = decodeURI(parsed.pathname).replace(/^\/+|\/+$/g, '');
  if (page === '') return null;
  if (/^llms(?:-full|-small)?\.txt$/.test(page) || page.startsWith('_llms-txt/')) return null;
  if (existsSync(path.join(SITE_PUBLIC, page))) return null;
  const [section, ...rest] = page.split('/');
  if (section === 'samples') {
    samples ??= new Set(
      JSON.parse(readFileSync(path.join(root, 'example/samples.catalog.json'), 'utf8')).map(({ slug }) => sampleName(slug))
    );
    return samples.has(rest.join('/')) ? null : `there is no sample page /${page}/`;
  }
  const pkg = PACKAGES.find((candidate) => candidate.api === section);
  if (pkg) {
    // Generated by starlight-typedoc at build time: check the symbol, not a file.
    if (rest.length === 0 || (rest.length === 1 && rest[0] === 'readme')) return null;
    const [kind, symbol] = rest;
    if (API_KINDS.has(kind) && symbol && pkg.exportsLower.has(symbol.toLowerCase())) return null;
    return `/${page}/ is not a page of the ${pkg.name} API reference (${pkg.name} exports no ${symbol ?? kind})`;
  }
  for (const candidate of [`${page}.md`, `${page}.mdx`, `${page}/index.md`, `${page}/index.mdx`]) {
    const file = path.join(SITE_DOCS, candidate);
    if (existsSync(file)) {
      const anchor = parsed.hash.slice(1);
      if (anchor && !anchorsOf(file).has(decodeURIComponent(anchor))) return `/${page}/ has no #${anchor}`;
      return null;
    }
  }
  return `there is no page /${page}/ in docs/src/content/docs`;
}

function checkUrl(file, line, url) {
  let parsed;
  try {
    parsed = new URL(url);
  } catch {
    return;
  }
  if (parsed.hostname === 'mapforge.dev' || parsed.hostname === 'www.mapforge.dev') {
    const problem = checkSiteUrl(url);
    if (problem) error(file, line, `Broken link ${url}: ${problem}.`);
    return;
  }
  const repo = REPO_URL.exec(url);
  if (repo && !existsSync(path.join(root, decodeURIComponent(repo[1])))) {
    error(file, line, `Broken link ${url}: there is no ${repo[1]} in the repository.`);
  }
}

// ---------------------------------------------------------------------------------------------
// The API a snippet uses.

function scriptKind(lang, code) {
  if (lang === 'tsx' || lang === 'jsx' || lang === 'js' || lang === 'javascript') return ts.ScriptKind.TSX;
  return /<\/?[A-Z][\w.]*[\s/>]/.test(code) ? ts.ScriptKind.TSX : ts.ScriptKind.TS;
}

/**
 * Checks the API that `code` uses. In a code block (`block`), imports and local declarations
 * count; in inline code, every name is looked up in the packages.
 */
function checkCode(code, kind, report, block) {
  const source = ts.createSourceFile('snippet.tsx', code, ts.ScriptTarget.Latest, true, kind);
  const declared = new Set();
  const imports = new Map(); // local name → { pkg, imported }
  const namespaces = new Map(); // `import * as X` → pkg
  const at = (node) => source.getLineAndCharacterOfPosition(node.getStart(source)).line;

  const addBinding = (name) => {
    if (ts.isIdentifier(name)) declared.add(name.text);
    else for (const element of name.elements) if (!ts.isOmittedExpression(element)) addBinding(element.name);
  };
  const collect = (node) => {
    if (ts.isImportDeclaration(node) && ts.isStringLiteral(node.moduleSpecifier)) {
      const from = node.moduleSpecifier.text;
      const pkg = packageNamed.get(from);
      if (!pkg && PACKAGES.some(({ name }) => from.startsWith(`${name}/`))) {
        report(at(node), `\`${from}\`: import from the package itself, not a path inside it.`);
      }
      const clause = node.importClause;
      if (clause?.name) {
        declared.add(clause.name.text);
        if (pkg) imports.set(clause.name.text, { pkg, imported: 'default', node: clause.name });
      }
      const bindings = clause?.namedBindings;
      if (bindings && ts.isNamespaceImport(bindings)) {
        declared.add(bindings.name.text);
        if (pkg) namespaces.set(bindings.name.text, pkg);
      } else if (bindings) {
        for (const element of bindings.elements) {
          declared.add(element.name.text);
          if (pkg) imports.set(element.name.text, { pkg, imported: (element.propertyName ?? element.name).text, node: element });
        }
      }
    } else if (
      (ts.isFunctionDeclaration(node) || ts.isClassDeclaration(node) || ts.isInterfaceDeclaration(node) ||
        ts.isTypeAliasDeclaration(node) || ts.isEnumDeclaration(node)) && node.name
    ) {
      declared.add(node.name.text);
    } else if (ts.isVariableDeclaration(node) || ts.isParameter(node)) {
      addBinding(node.name);
    }
    ts.forEachChild(node, collect);
  };
  if (block) collect(source);

  for (const { pkg, imported, node } of imports.values()) {
    if (!pkg.exports.has(imported)) {
      report(at(node), imported === 'default'
        ? `${pkg.name} has no default export.`
        : `\`${imported}\` is not exported by ${pkg.name}.`);
    }
  }

  /** What an identifier in this snippet refers to among the packages' exports, if anything. */
  const resolve = (name) => {
    const imported = imports.get(name);
    if (imported) {
      const entry = imported.pkg.exports.get(imported.imported);
      return entry ? { pkg: imported.pkg, entry, name: imported.imported } : { missing: true };
    }
    if (declared.has(name)) return null;
    const found = lookup(name);
    return found ? { ...found, name } : null;
  };

  const checkElement = (node) => {
    const tag = node.tagName;
    let target;
    let label;
    if (ts.isIdentifier(tag)) {
      label = tag.text;
      if (!/^[A-Z]/.test(label)) return;
      target = resolve(label);
      if (target?.missing) return; // reported with the import
      if (!target) {
        if (!declared.has(label) && !EXTERNAL_COMPONENTS.has(label)) {
          report(at(tag), `\`<${label}>\` is not exported by ${PACKAGES.map(({ name }) => name).join(' or ')}${block ? ', imported or declared in the snippet' : ''}.`);
        }
        return;
      }
    } else if (ts.isPropertyAccessExpression(tag) && ts.isIdentifier(tag.expression) && namespaces.has(tag.expression.text)) {
      const pkg = namespaces.get(tag.expression.text);
      label = tag.getText(source);
      const entry = pkg.exports.get(tag.name.text);
      if (!entry) return report(at(tag), `\`${tag.name.text}\` is not exported by ${pkg.name}.`);
      target = { pkg, entry, name: tag.name.text };
    } else {
      return;
    }
    if (!target.entry.props) return;
    for (const attribute of node.attributes.properties) {
      if (!ts.isJsxAttribute(attribute)) continue;
      const prop = attribute.name.getText(source);
      if (prop === 'key' || prop === 'ref' || target.entry.props.has(prop)) continue;
      report(at(attribute), `\`<${label}>\` has no prop \`${prop}\` (${target.pkg.name}'s ${target.name}).`);
    }
  };

  const checkMember = (node) => {
    if (!ts.isIdentifier(node.expression) || !ts.isIdentifier(node.name)) return;
    // `<X.Y>`: checked as a component.
    if ((ts.isJsxOpeningElement(node.parent) || ts.isJsxSelfClosingElement(node.parent) || ts.isJsxClosingElement(node.parent)) && node.parent.tagName === node) return;
    const object = node.expression.text;
    const member = node.name.text;
    if (namespaces.has(object)) {
      const pkg = namespaces.get(object);
      if (!pkg.exports.has(member)) report(at(node), `\`${member}\` is not exported by ${pkg.name}.`);
      return;
    }
    const target = resolve(object);
    if (!target || target.missing || !target.entry.members) return;
    if (!target.entry.members.has(member)) {
      report(at(node), `\`${object}.${member}\`: ${target.pkg.name}'s \`${target.name}\` has no \`${member}\`.`);
    }
  };

  const checkHook = (node) => {
    if (!ts.isIdentifier(node.expression)) return;
    const hook = node.expression.text;
    if (!/^use[A-Z]/.test(hook) || REACT_HOOKS.has(hook) || declared.has(hook) || lookup(hook)) return;
    if (OUR_HOOK.test(hook)) report(at(node), `\`${hook}\` is not exported by ${PACKAGES.map(({ name }) => name).join(' or ')}.`);
  };

  const visit = (node) => {
    if (ts.isJsxOpeningElement(node) || ts.isJsxSelfClosingElement(node)) checkElement(node);
    else if (ts.isPropertyAccessExpression(node)) checkMember(node);
    else if (ts.isCallExpression(node)) checkHook(node);
    ts.forEachChild(node, visit);
  };
  visit(source);
}

function checkInlineCode(file, line, code) {
  const report = (_, message) => error(file, line, message);
  if (/^<[A-Z]/.test(code)) return checkCode(code, ts.ScriptKind.TSX, report, false);
  // `geometryEngine.buffer` or `useGeoView()`. A bare `useGeodeticCalculations` is a prop, not a hook.
  const expression = /^[A-Za-z_$][\w$]*\.[A-Za-z_$][\w$]*/.exec(code)?.[0] ?? /^use[A-Z]\w*\(/.exec(code)?.[0];
  if (expression) checkCode(expression.endsWith('(') ? `${expression})` : expression, ts.ScriptKind.TS, report, false);
}

// ---------------------------------------------------------------------------------------------
// A skill.

function filesIn(dir) {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    if (entry.name.startsWith('.')) return [];
    const full = path.join(dir, entry.name);
    return entry.isDirectory() ? filesIn(full) : [full];
  });
}

function checkFrontmatter(file, dirName, text) {
  if (!text.startsWith('---\n')) {
    error(file, 1, 'SKILL.md must start with YAML frontmatter (---).');
    return null;
  }
  const end = text.indexOf('\n---', 4);
  if (end === -1) {
    error(file, 1, 'The frontmatter is not closed with ---.');
    return null;
  }
  let data;
  try {
    data = YAML.parse(text.slice(4, end), { uniqueKeys: true, strict: true });
  } catch (e) {
    error(file, 1, `The frontmatter is not valid YAML: ${e.message.split('\n')[0]}`);
    return null;
  }
  if (!data || typeof data !== 'object' || Array.isArray(data)) {
    error(file, 1, 'The frontmatter must be a mapping.');
    return null;
  }
  for (const key of Object.keys(data)) {
    if (!SPEC_FIELDS.has(key)) error(file, 1, `\`${key}\` is not an Agent Skills field (allowed: ${[...SPEC_FIELDS].join(', ')}). Put other data under \`metadata\`.`);
  }
  const { name, description, compatibility, license, metadata } = data;
  if (typeof name !== 'string' || !name) error(file, 1, '`name` is required.');
  else {
    if (name.length > MAX_NAME) error(file, 1, `\`name\` is ${name.length} characters (at most ${MAX_NAME}).`);
    if (!NAME.test(name)) error(file, 1, '`name` must be lowercase letters, digits and single hyphens, with no hyphen at either end.');
    if (name !== dirName) error(file, 1, `\`name\` is "${name}" but the folder is "${dirName}": they must match.`);
    if (/anthropic|claude/.test(name)) error(file, 1, '`name` must not contain "anthropic" or "claude".');
  }
  if (typeof description !== 'string' || !description.trim()) error(file, 1, '`description` is required.');
  else {
    if (description.length > MAX_DESCRIPTION) error(file, 1, `\`description\` is ${description.length} characters (at most ${MAX_DESCRIPTION}).`);
    if (XML_TAG.test(description)) error(file, 1, '`description` must not contain XML tags (write MapView, not <MapView>).');
  }
  if (compatibility !== undefined) {
    if (typeof compatibility !== 'string' || !compatibility || compatibility.length > MAX_COMPATIBILITY) {
      error(file, 1, `\`compatibility\` must be 1–${MAX_COMPATIBILITY} characters.`);
    }
  }
  if (license !== undefined && typeof license !== 'string') error(file, 1, '`license` must be a string.');
  if (data['allowed-tools'] !== undefined && typeof data['allowed-tools'] !== 'string') {
    error(file, 1, '`allowed-tools` must be a space-separated string.');
  }
  if (metadata !== undefined) {
    const valid = metadata && typeof metadata === 'object' && !Array.isArray(metadata) &&
      Object.values(metadata).every((value) => typeof value === 'string');
    if (!valid) error(file, 1, '`metadata` must map strings to strings (quote numbers and booleans).');
  }
  return data;
}

function checkSkill(dir) {
  const dirName = path.basename(dir);
  const skillFile = path.join(dir, 'SKILL.md');
  if (!existsSync(skillFile)) {
    error(dir, 1, 'A skill folder needs a SKILL.md.');
    return null;
  }
  const text = readFileSync(skillFile, 'utf8');
  const data = checkFrontmatter(skillFile, dirName, text);
  const lineCount = text.split('\n').length;
  if (lineCount > MAX_LINES) error(skillFile, MAX_LINES, `SKILL.md is ${lineCount} lines (keep it under ${MAX_LINES}; move detail into references/).`);
  const tokens = Math.round(text.length / 4);
  if (tokens > MAX_TOKENS) warn(skillFile, 1, `SKILL.md is about ${tokens} tokens (the spec recommends under ${MAX_TOKENS}).`);

  const files = filesIn(dir);
  const reached = new Set([skillFile]);
  const queue = [skillFile];
  while (queue.length > 0) {
    const file = queue.shift();
    if (!file.endsWith('.md')) continue;
    const markdown = parseMarkdown(readFileSync(file, 'utf8'));
    const reach = (target) => {
      if (!reached.has(target) && existsSync(target) && statSync(target).isFile()) {
        reached.add(target);
        queue.push(target);
      }
    };

    for (const { line, target } of markdown.links) {
      if (/^[a-z][a-z0-9+.-]*:/i.test(target)) {
        checkUrl(file, line, target);
        continue;
      }
      const [pathPart, anchor] = target.split('#');
      if (target.startsWith('/')) {
        error(file, line, `Link ${target}: use a path relative to the file, or a full https://mapforge.dev URL.`);
        continue;
      }
      const resolved = pathPart ? path.resolve(path.dirname(file), decodeURIComponent(pathPart)) : file;
      if (resolved !== dir && !resolved.startsWith(dir + path.sep)) {
        error(file, line, `Link ${target} leaves the skill's folder: the plugin and the npm package ship only the folder.`);
        continue;
      }
      if (!existsSync(resolved)) {
        error(file, line, `Broken link ${target}: there is no ${rel(resolved)}.`);
        continue;
      }
      if (anchor && resolved.endsWith('.md') && !anchorsOf(resolved).has(decodeURIComponent(anchor))) {
        error(file, line, `Broken link ${target}: ${rel(resolved)} has no heading #${anchor}.`);
      }
      reach(resolved);
    }

    // `references/x.md`-style paths in inline code count as references too.
    for (const { line, code } of markdown.inline) {
      if (/^(?:references|scripts|assets)\/[\w./-]+$/.test(code)) {
        const resolved = path.join(dir, code);
        if (!existsSync(resolved)) error(file, line, `\`${code}\` does not exist in the skill's folder.`);
        else reach(resolved);
      }
      checkInlineCode(file, line, code);
    }

    for (const fence of markdown.fences) {
      if (!CODE_LANGS.has(fence.lang)) continue;
      const code = fence.code.join('\n');
      checkCode(code, scriptKind(fence.lang, code), (line, message) => error(file, fence.line + 1 + line, message), true);
    }
  }
  for (const file of files) {
    if (!reached.has(file)) error(file, 1, `${rel(file)} is not linked from SKILL.md (directly or through a linked file), so an agent never finds it.`);
  }
  return data;
}

// ---------------------------------------------------------------------------------------------
// Distribution: the marketplace and the packages.

function checkMarketplace(skills) {
  const file = path.join(root, '.claude-plugin/marketplace.json');
  if (!existsSync(file)) return error(file, 1, 'The Claude Code marketplace is missing.');
  let marketplace;
  try {
    marketplace = JSON.parse(readFileSync(file, 'utf8'));
  } catch (e) {
    return error(file, 1, `Not valid JSON: ${e.message}`);
  }
  const plugins = marketplace.plugins ?? [];
  const names = new Set(plugins.map((plugin) => plugin.name));
  for (const plugin of plugins) {
    if (!NAME.test(plugin.name ?? '')) error(file, 1, `Plugin name "${plugin.name}" must be kebab-case.`);
    const source = typeof plugin.source === 'string' ? plugin.source : null;
    if (!source?.startsWith('./')) {
      error(file, 1, `Plugin ${plugin.name}: its source must be a ./ path to a skill folder.`);
      continue;
    }
    const dir = path.resolve(root, source);
    const skill = skills.get(path.basename(dir));
    if (path.dirname(dir) !== SKILLS_DIR || !skill) {
      error(file, 1, `Plugin ${plugin.name}: ${source} is not a skill folder in skills/.`);
    } else if (skill.name !== plugin.name) {
      error(file, 1, `Plugin ${plugin.name} ships the skill ${skill.name}: name them the same.`);
    }
    for (const dependency of plugin.dependencies ?? []) {
      const dependencyName = typeof dependency === 'string' ? dependency : dependency.name;
      if (!names.has(dependencyName)) error(file, 1, `Plugin ${plugin.name} depends on ${dependencyName}, which the marketplace doesn't list.`);
    }
  }
  for (const dirName of skills.keys()) {
    if (!plugins.some((plugin) => plugin.source === `./skills/${dirName}`)) {
      error(file, 1, `skills/${dirName} has no plugin in the marketplace.`);
    }
  }
}

function checkPackages(skills, pack) {
  for (const pkg of PACKAGES) {
    const manifestFile = path.join(root, pkg.dir, 'package.json');
    const manifest = JSON.parse(readFileSync(manifestFile, 'utf8'));
    if (!skills.has(pkg.name)) error(SKILLS_DIR, 1, `${pkg.name} has no skill: add skills/${pkg.name}/SKILL.md.`);
    if (!manifest.files?.includes('skills')) error(manifestFile, 1, '`files` must include "skills", to ship the skill.');
    if (!manifest.scripts?.prepack?.includes('pack-skill.mjs copy')) error(manifestFile, 1, '`prepack` must run scripts/pack-skill.mjs copy.');
    if (!manifest.scripts?.postpack?.includes('pack-skill.mjs clean')) error(manifestFile, 1, '`postpack` must run scripts/pack-skill.mjs clean.');
    if (!pack || !skills.has(pkg.name)) continue;

    const output = execFileSync('npm', ['pack', '--dry-run', '--json'], {
      cwd: path.join(root, pkg.dir),
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'inherit'],
    });
    // The lifecycle scripts print before the JSON. npm 11 prints an array, npm 12 an object.
    const json = JSON.parse(output.slice(output.search(/^[[{]\s*$/m)));
    const [tarball] = Array.isArray(json) ? json : Object.values(json);
    const shipped = new Set(tarball.files.map((entry) => entry.path));
    const skillDir = path.join(SKILLS_DIR, pkg.name);
    for (const file of filesIn(skillDir)) {
      const expected = `skills/${pkg.name}/${path.relative(skillDir, file).split(path.sep).join('/')}`;
      if (!shipped.has(expected)) error(manifestFile, 1, `The ${pkg.name} tarball is missing ${expected}.`);
    }
    if (existsSync(path.join(root, pkg.dir, 'skills'))) error(manifestFile, 1, `postpack left ${pkg.dir}/skills behind.`);
    console.log(`${pkg.name}@${tarball.version}: the tarball ships skills/${pkg.name}/ (${filesIn(skillDir).length} files).`);
  }
}

// ---------------------------------------------------------------------------------------------

loadApi();
const skills = new Map();
if (existsSync(SKILLS_DIR)) {
  for (const entry of readdirSync(SKILLS_DIR, { withFileTypes: true })) {
    if (!entry.isDirectory() || entry.name.startsWith('.')) continue;
    const data = checkSkill(path.join(SKILLS_DIR, entry.name));
    if (data) skills.set(entry.name, data);
  }
}
checkMarketplace(skills);
checkPackages(skills, process.argv.includes('--pack'));

const annotate = process.env.GITHUB_ACTIONS === 'true';
for (const [level, list] of [['warning', warnings], ['error', errors]]) {
  for (const { file, line, message } of list) {
    console.log(annotate ? `::${level} file=${file},line=${line}::${message}` : `${level}: ${file}:${line}: ${message}`);
  }
}
if (errors.length > 0) {
  console.log(`\n${errors.length} problem(s) in the agent skills.`);
  process.exit(1);
}
console.log(`The agent skills are valid: ${[...skills.keys()].join(', ')}.`);
