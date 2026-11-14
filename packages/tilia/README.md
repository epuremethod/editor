# @tilia/editor

The rendering of [`@epure/editor`](https://www.npmjs.com/package/@epure/editor):
React over contentEditable, input events into acts, and block views keyed by
id through [tilia](https://tiliajs.dev).

## Install

```sh
npm install @tilia/editor @epure/editor tilia @tilia/react react react-dom @rescript/runtime
```

ReScript projects also need `@rescript/react`.

## ReScript

Add `@tilia/editor` and `@epure/editor` to the `dependencies` of
`rescript.json`, and use the `TiliaEditor` namespace: `TiliaEditor.View`
edits the sections of a storage, `TiliaEditor.Block` edits one line of
markdown in place, and `TiliaEditor.Rule` draws and edits the atoms of a
format.

The package ships its sources and their compiled modules, with the suffix
`.mjs`, under `src/`.

## JavaScript

```js
import { Block, Rule, View } from "@tilia/editor";
```

Its types are written by hand: `Block` is typed, and `View` and `Rule`
loosely.

## License

MIT
