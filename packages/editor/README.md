# @epure/editor

The core of a block editor over sections of markdown: the types, the pure
model, the notation and the storage port. It depends on nothing but the
ReScript runtime.

A rendering binding, such as [`@tilia/editor`](https://www.npmjs.com/package/@tilia/editor),
draws the model in the browser.

## Install

```sh
npm install @epure/editor @rescript/runtime
```

## ReScript

Add `@epure/editor` to the `dependencies` of `rescript.json`, and use the
`Editor` namespace:

```rescript
let page = Editor.Page.read(text, ~blocks=[{kinds: [{name: "note", label: "Note"}]}])
let doc = Editor.Storage.read(page.section)
```

The package ships its sources and their compiled modules, with the suffix
`.mjs`, under `src/`.

## JavaScript

```js
import { Page, Storage } from "@epure/editor";

const page = Page.read(text, [{ kinds: [{ name: "note", label: "Note" }] }]);
const doc = Storage.read(page.section);
```

The entry exports `Doc`, `Section`, `Notation`, `Page`, `Blocks`,
`Shortcut` and `Storage`. Its types are written by hand and cover the functions above;
the rest is typed loosely.

## License

MIT
