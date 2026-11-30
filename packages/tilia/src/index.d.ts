import type { ReactElement } from "react";

/** Where the caret goes in a block: "start", "end", or an offset. */
export type At = "start" | "end" | number;

/** What a `Block` exposes through its `ref`. */
export type BlockHandle = { focus: (at: At) => void };

/** The props of a `Block`: one line of markdown edited in place. The
 * shortcuts are `@epure/editor`'s. `blocks` are the host's blocks: their
 * formats and notations make the line's inline atoms, such as `$S^1$`, and
 * their rules draw them. A line is never a heading or an item. */
export type BlockProps = {
  markdown: string;
  onChange: (markdown: string) => void;
  onEnter?: (halves: unknown) => void;
  onBackspaceAtStart?: () => void;
  onLeave?: () => void;
  shortcuts?: Array<(typed: any) => any>;
  blocks?: Array<Blocks>;
  tag?: "span" | "p" | "li" | "h3";
  editable?: boolean;
  ref?: { current: BlockHandle | null };
};

export declare const Block: {
  /** The id of the one block a `Block` edits. */
  id: string;
  /** A DOM id prefix made from `React.useId()`. */
  prefixOf: (raw: string) => string;
  /** The length of a line in the unit of `focus`, read with the same
   * blocks. An atom counts as its reference. */
  length: (markdown: string, blocks?: Array<Blocks>) => number;
  make: (props: BlockProps) => ReactElement;
  [name: string]: any;
};

/** A rule tells the view how to draw and edit the atoms of one format. Its
 * shape is ReScript's: build it with `Rule.make`. */
export declare const Rule: {
  make: (rule: { data: any; view: any }) => any;
  [name: string]: any;
};

/** What a package adds to the editor: its own `:::` blocks by name, with
 * the format of their atom, its callout kinds with their labels, the
 * formats of an atom written `{{format value}}`, its notations, its
 * shortcuts, the rules that draw its atoms by format, and the marks of its
 * code spans. A removable kind draws a × that removes the callout. A code
 * span whose text starts with a mark's `prefix` draws with the class
 * `code--<name>`. A word of letters, digits and dashes between the prefix
 * and the first space adds `code--<name>-<word>`. The prefix, the word and
 * one space do not show while no caret is in the span. */
export type Blocks = {
  colons?: Record<string, string>;
  kinds?: Array<{ name: string; label: string; removable?: boolean }>;
  formats?: Array<string>;
  notations?: Array<{ format: string; start: string; end: string; block?: boolean }>;
  shortcuts?: Array<(typed: any) => any>;
  rules?: Record<string, any>;
  marks?: Array<{ prefix: string; name: string }>;
};

export declare const Blocks: {
  /** The blocks of several packages as one. When two blocks name the same
   * `:::` block, kind, format or code prefix, the later blocks win. Their
   * shortcuts come first. */
  merge: (all: Array<Blocks>) => Blocks;
  /** The blocks without their rules, as `@epure/editor`'s `Page.read`
   * takes them. */
  core: (blocks: Blocks) => Omit<Blocks, "rules">;
  [name: string]: any;
};

/** What a host answers for a code block. `html` is the code with spans
 * around its words: its text is the code, character for character.
 * `attributes` go on the block's `<pre>`. A `class` is added after the
 * class `code`, and an `id` is ignored. */
export type Highlighted = { html?: string; attributes?: Record<string, string> };

/** A host's highlighter. The view calls it for each code block with the
 * block's language and code, and with the languages of the code blocks
 * directly before and after it, `undefined` where that neighbour is not a
 * code block. `undefined` as the answer leaves the block as plain text.
 * A view the person may only read draws `html` in place of the code. A view
 * the person edits keeps the code as text and draws `html` in a layer over
 * it. Keep the same function between renders: a new one draws every code
 * block again. */
export type Highlight = (
  language: string,
  code: string,
  before: string | undefined,
  after: string | undefined,
) => Highlighted | undefined;

/** The editor's view. `View.prepare` makes the state of an editor over a
 * section, with the host's blocks merged. `View.make` is the React
 * component that edits the sections of a storage; its props are ReScript's
 * labeled arguments, `highlight` is a `Highlight`, and `onFollow` receives
 * the address of a link the person opens from its card. */
export declare const View: {
  prepare: (section: Section, blocks?: Array<Blocks>, doc?: unknown) => any;
  make: (props: any) => ReactElement;
  [name: string]: any;
};

/** A section as `@epure/editor` stores it. */
export type Section = {
  id: string;
  blocks: Array<[id: string, markdown: string]>;
  atoms: Array<{ id: string; format: string; value: unknown; placement: Record<string, unknown> }>;
  uses: Array<[key: string, row: string]>;
};

/** The answer of a three-way merge of one entry. */
export type Merged<V> = { TAG: "Merged"; _0: V } | "Conflict";

/** A host's own merge of a text that both sides changed. */
export type TextMerge = (original: string, local: string, remote: string) => Merged<string>;

/** What a host knows about its markdown text: the blocks of its packages,
 * merged. It is read once, when the field mounts. */
export type MarkdownOptions = {
  blocks?: Array<Blocks>;
};

/** What reads and writes the text between the two `---` lines of a
 * frontmatter. `over` is the text as it was. */
export type FrontmatterEncoder = {
  read: (text: string) => unknown | undefined;
  write: (value: unknown, over: string) => string;
};

/** The encoder of a frontmatter written as YAML. A write changes only the
 * bytes of a value that differs, so a comment, the order of the keys and
 * the spaces stay. */
export declare const Yaml: {
  encoder: FrontmatterEncoder;
  [name: string]: any;
};

/** The engine of one markdown text, with no drawing: the text, the pause,
 * and the frontmatter as a value. */
export type MarkdownEngine<Front = Record<string, unknown>> = {
  /** The frontmatter as its encoder reads it, a tilia object. Empty when
   * the text has none, or when it does not read. A write to a key is an
   * edit. */
  json: Record<string, unknown>;
  /** The host's value, a tilia object: what its parser answers, or the
   * frontmatter itself with no parser. A write to a key is an edit. */
  front: { value: Front | undefined };
  /** The whole text as it stands. */
  text: () => string;
  /** A new text from the host, merged with the changes the host has not
   * received, over the text last given or received. The blocks merge by
   * key and their texts by words, and the frontmatter merges key by key.
   * Where both sides changed one place, the local change stays. The host
   * receives the merged text after the pause when it differs. `base` is the
   * text the new text was made over, such as the last text the server
   * saved: name it when the host received a text it did not save, or the
   * merge drops that text's changes. */
  land: (markdown: string, base?: string) => void;
  /** Whether the text holds a change the host has not received. */
  unsaved: () => boolean;
  /** Gives the host the text now. */
  flush: () => void;
  /** Watches again after a close. */
  start: () => void;
  /** Gives the host a waiting text and stops the watch and the pause. */
  close: () => void;
  [name: string]: any;
};

export declare const Markdown: {
  /** Makes the engine of a text. `onChange` gives the whole text, only
   * when it differs from the last text given or received, `pause`
   * milliseconds after the last edit (300 by default). `encoder` reads
   * the frontmatter, YAML by default. `front` parses its JSON into the
   * host's value, an object that reads as JSON; a frontmatter it refuses
   * gives no value and stays as it was. `default` is the value of a text
   * with no frontmatter, written at the first change. ReScript callers
   * pass these as labelled arguments. */
  make: <Front = Record<string, unknown>>(
    markdown: string,
    onChange: (markdown: string) => void,
    options?: MarkdownOptions,
    pause?: number,
    encoder?: FrontmatterEncoder,
    front?: (json: unknown) => Front | undefined,
    defaultValue?: Front,
  ) => MarkdownEngine<Front>;
  [name: string]: any;
};

/** The props of a `MarkdownField`: one markdown text edited in place, with
 * its frontmatter as fields above the text. Either the host gives
 * `markdown` and `onChange`, and the field makes its own engine: a new
 * `markdown` replaces the content, and `onChange` gives the whole text
 * after `pause` milliseconds without an edit (300 by default). Or the host
 * gives the `engine` it made with `Markdown.make`. `fields: false` draws
 * no field of the frontmatter. `editable: false` is for a person who may
 * only read. `highlight` colours the code blocks. `onFollow` receives the
 * address of a link the person opens from its card; with none, an address
 * on the same site opens in the same tab, and any other in a new tab. */
export type MarkdownFieldProps = {
  markdown?: string;
  onChange?: (markdown: string) => void;
  options?: MarkdownOptions;
  pause?: number;
  engine?: MarkdownEngine<any>;
  fields?: boolean;
  editable?: boolean;
  highlight?: Highlight;
  onFollow?: (href: string) => void;
};

export declare const MarkdownField: {
  make: (props: MarkdownFieldProps) => ReactElement;
  [name: string]: any;
};

/** The frontmatter of an engine as fields, one for each key. Each field
 * is a label with `data-front`, its key, and `data-kind`, its kind:
 * - `text`: a line of markdown, a `Block` drawn as a `span` with the
 *   engine's blocks, so it can hold inline math. An empty value reads as
 *   an empty line.
 * - `list`: a list that holds at least one item, and only texts. A `ul`
 *   of `Block`s drawn as `li`. Enter adds an item after the caret's;
 *   Backspace at the start of an item removes it when it is empty, or
 *   joins it to the item before.
 * - `number`, `date`, `box`: a bare input.
 * - `source`: any other list, and a map, as the encoder writes it,
 *   read-only. */
export declare const FrontFields: {
  make: (props: { engine: MarkdownEngine<any>; editable?: boolean }) => ReactElement;
  [name: string]: any;
};

/** A conflict the host keeps: the section before the edit, and the edit. */
export type SectionConflict = { original: Section; local: Section };

/** What a `SectionEditor` exposes through its `ref`. */
export type SectionEditorHandle = { flush: () => void };

/** The props of a `SectionEditor`: one section kept on a server. `section`
 * is the section as it stands and `version` the host's token for it; a
 * section given with a new version lands, and versions are compared by
 * value. `onUpdate` gives the whole section and the version that stood at
 * the first unsaved change, `pause` milliseconds after that change (1000
 * by default), or at once for an act that changes the list of blocks. The
 * host passes no merge; `text` replaces the editor's merge of a text.
 * `blocks` are the blocks of its packages, merged. `highlight` colours the
 * code blocks. `onFollow` receives the address of a link the person opens
 * from its card, as on a `MarkdownField`. */
export type SectionEditorProps<Version> = {
  section: Section;
  version: Version;
  onUpdate: (section: Section, over: Version) => void;
  pause?: number;
  blocks?: Array<Blocks>;
  text?: TextMerge;
  conflicts?: Array<SectionConflict>;
  onDone?: () => void;
  mint?: () => string;
  mintAtom?: () => string;
  paste?: (file: File) => { format: string; value: unknown; uses: Array<[string, string]> } | undefined;
  editable?: boolean;
  paneAt?: Element;
  onFollow?: (href: string) => void;
  prefix?: string;
  ref?: { current: SectionEditorHandle | null };
  highlight?: Highlight;
};

export declare const SectionEditor: {
  make: <Version>(props: SectionEditorProps<Version>) => ReactElement;
  [name: string]: any;
};

/** A section kept on a server, with no drawing: what `SectionEditor` draws.
 * Give `state`, `storage` and `merge` to `View.make`. */
export type SyncHandle<Version> = {
  state: any;
  storage: any;
  merge: any;
  unsaved: () => boolean;
  flush: () => void;
  hold: () => void;
  land: (section: Section, version: Version) => Array<string>;
  conflicts: (conflicts: Array<SectionConflict>) => void;
  close: () => void;
};

export declare const Sync: {
  make: <Version>(
    section: Section,
    version: Version,
    onUpdate: (section: Section, over: Version) => void,
    pause?: number,
    blocks?: Array<Blocks>,
    text?: TextMerge,
  ) => SyncHandle<Version>;
  [name: string]: any;
};
