# expo-arcgis

The native **ArcGIS Maps SDK** for React Native, as [Expo modules](https://docs.expo.dev/modules/overview/).
The ArcGIS Maps SDKs for **Kotlin** (Android) and **Swift** (iOS) sit behind a declarative,
SDK-faithful component API.

📖 **[Documentation & samples →](https://mapforge.dev)**

## Packages

| Package | Status | What it is |
| --- | --- | --- |
| [`expo-arcgis`](packages/expo-arcgis#readme) | [on npm](https://www.npmjs.com/package/expo-arcgis) | The core. It provides maps and scenes (`<MapView>` / `<SceneView>`), layers, graphics, geometry and editing, plus query, analysis, geocoding, routing, offline, real-time and authentication. |
| [`expo-arcgis-toolkit`](packages/expo-arcgis-toolkit#readme) | [on npm](https://www.npmjs.com/package/expo-arcgis-toolkit) | The ArcGIS Maps SDK Toolkits' components, built on the core: a compass, a scalebar, search, bookmarks, popups, feature forms, offline map areas, sign-in, augmented reality views and more. |

Add the core to an Expo app with:

```sh
npx expo install expo-arcgis
```

Add the Toolkit's components with `npx expo install expo-arcgis-toolkit`.

Setup, requirements and the API are in [its README](packages/expo-arcgis#readme) and in the documentation.

## AI agents

Each package has an [Agent Skill](https://agentskills.io) in [`skills/`](skills), so coding agents
write code for these packages, not ArcGIS JavaScript code. In Claude Code:

```text
/plugin marketplace add alex-krassavin/expo-arcgis
/plugin install expo-arcgis-toolkit@expo-arcgis
```

The `expo-arcgis-toolkit` plugin installs the `expo-arcgis` plugin with it. For Codex, Cursor,
Gemini CLI, GitHub Copilot and other agents:

```sh
npx skills add alex-krassavin/expo-arcgis
```

The npm packages ship their skills too, and the docs are served as text at
[mapforge.dev/llms.txt](https://mapforge.dev/llms.txt). Each agent's steps are in
[AI agents](https://mapforge.dev/guides/ai-agents/).

## Repository

- `packages/`: the npm packages, as npm workspaces.
- `example/`: an Expo app that runs every sample.
- `docs/`: the documentation site (Astro Starlight), published at mapforge.dev.
- `skills/`: the packages' Agent Skills. `.claude-plugin/marketplace.json` makes the repository a
  Claude Code plugin marketplace, and each package ships its skill (`scripts/pack-skill.mjs`).
- `scripts/native-harness.js`: builds the packages in a fresh app for each supported Expo SDK, the
  way CI does.

## Development

```sh
npm install                 # installs every package and builds the core
npm run build -w expo-arcgis-toolkit
npm run check:api           # also: check:package, check:parity, check:skills, test, lint
node scripts/native-harness.js --sdk 57 --platform android   # or ios, js
```

## Security

To report a vulnerability, see [SECURITY.md](SECURITY.md).

## License

MIT © Alexandr Krassavin. See [LICENSE](LICENSE).
