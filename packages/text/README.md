# @epure/text

The core of a block editor over sections of markdown: the types, the pure
model, the notation and the storage port. It depends on nothing but the
ReScript runtime.

A rendering binding, such as [`@epure/editor`](https://www.npmjs.com/package/@epure/editor),
draws the model in the browser.

## Install

```sh
npm install @epure/text @rescript/runtime
```

## ReScript

Add `@epure/text` to the `dependencies` of `rescript.json`, and use the
`Text` namespace:

```rescript
let page = Text.Page.read(text, ~blocks=[{kinds: [{name: "note", label: "Note"}]}])
let doc = Text.Storage.read(page.section)
```

The package ships its sources and their compiled modules, with the suffix
`.mjs`, under `src/`.

## JavaScript

```js
import { Page, Storage } from "@epure/text";

const page = Page.read(text, [{ kinds: [{ name: "note", label: "Note" }] }]);
const doc = Storage.read(page.section);
```

The entry exports `Doc`, `Section`, `Notation`, `Page`, `Blocks`,
`Shortcut` and `Storage`. Its types are written by hand and cover the functions above;
the rest is typed loosely.

## License

MIT
