/** An id of a block, an atom or a section. */
export type Id = string;

/** A document as the model holds it. Its shape is ReScript's: read it
 * through the functions of this package rather than by its fields. */
export interface Doc {
  readonly [field: string]: unknown;
}

/** One atom of a section: a format, a value of the format's shape, and a
 * placement the view owns. */
export type SectionAtom = {
  id: Id;
  format: string;
  value: unknown;
  placement: Record<string, unknown>;
};

/** A section as stored: each block as an id and its markdown row, the
 * atoms, and the uses `[<atom id>.<slot>, <row id>]`. */
export type Section = {
  id: Id;
  blocks: Array<[Id, string]>;
  atoms: Array<SectionAtom>;
  uses: Array<[string, string]>;
};

/** The port a host gives the editor: its sections, how to replace them, and
 * how to merge a row that landed from another client. */
export type SectionStorage = {
  sections: Array<Section>;
  update: (sections: Array<Section>) => void;
  merge: (base: Section, local: Section, remote: Section) => Section;
};

/** A shorter spelling of an atom in a file, which the host adds: `$` and
 * `$` for a formula in a line, `$$` and `$$` with `block` for one that is a
 * block. */
export type BlocksNotation = {
  format: string;
  start: string;
  end: string;
  block?: boolean;
};

/** A callout kind, with the label the view draws. A removable kind draws a
 * × that removes the callout. */
export type BlocksKind = { name: string; label: string; removable?: boolean };

/** What a package adds to the editor: its own `:::` blocks by name, with
 * the format of their atom, its callout kinds, the formats of an atom
 * written `{{format value}}`, its notations and its shortcuts. */
export type Blocks = {
  colons?: Record<string, string>;
  kinds?: Array<BlocksKind>;
  formats?: Array<string>;
  notations?: Array<BlocksNotation>;
  shortcuts?: Array<ShortcutFn>;
};

/** A markdown file read as a page: its frontmatter, its blocks, its tail
 * and the section the editor edits. */
export type PageFile = {
  front: string;
  blocks: Record<string, unknown>;
  tail: Array<string>;
  section: Section;
  given: Record<string, string>;
  rules: { formats: Array<string>; notations: Array<BlocksNotation>; ids: Array<Id> };
  spelt: Record<Id, { format: string; value: string; source: string }>;
};

/** A line of inline markdown as the model holds it. The content's shape is
 * ReScript's. */
export type PageLine = {
  content: { text: string; marks: Array<unknown> };
  atoms: Record<Id, { format: string; value: unknown; placement: Record<string, unknown> }>;
};

/** What a shortcut receives: the documents before and after an input, the
 * block typed in, the text inserted and the caret. */
export type Typed = {
  before: Doc;
  doc: Doc;
  block: Id;
  inserted: string;
  caret: number;
  mint: () => Id;
  mintAtom: () => Id;
};

/** A shortcut answers a new document, or `undefined` when it does not apply. */
export type ShortcutFn = (typed: Typed) => Doc | undefined;

export declare const Doc: {
  textOf: (atom: { format: string; value: unknown; placement: Record<string, unknown> }) => string | undefined;
  [name: string]: any;
};

/** Holds types only in ReScript: empty at run time. */
export declare const Section: {};

export declare const Identity: {
  /** The texts of an edited file, one for each block, as a section over
   * `base`: a block that stays keeps its id, and a new one takes `mint()`. */
  read: (base: Section, texts: Array<string>, mint: () => Id) => Section;
  [name: string]: any;
};

export declare const Notation: {
  read: (source: string, plain?: boolean, block?: boolean) => { doc: Doc; labeled: boolean };
  write: (doc: Doc, labels?: boolean) => string;
  [name: string]: any;
};

export declare const Page: {
  /** The format name of a page block: "markdown". */
  format: string;
  /** Read a markdown file with the host's `blocks`, merged. `mint` gives
   * each new block and atom its id. With `base`, the section the file was
   * written from, a block that stays keeps its id, and so does an atom whose
   * format and value stay. */
  read: (
    text: string,
    blocks?: Array<Blocks>,
    single?: boolean,
    base?: Section,
    mint?: () => Id,
  ) => PageFile;
  /** Write the section back into the file it was read from. A page read
   * from an empty text writes a section that has no file yet. */
  write: (page: PageFile, section: Section) => string;
  /** Read one line of inline markdown with the host's `blocks`: its
   * content, with a reference in place of each inline atom, and those
   * atoms by id. A line is never a heading or an item. */
  readLine: (markdown: string, blocks?: Array<Blocks>) => PageLine;
  /** Write a line back with the host's `blocks`: an inline atom takes its
   * first notation that reads back as the atom, or `{{format value}}`. */
  writeLine: (
    content: PageLine["content"],
    atoms: PageLine["atoms"],
    blocks?: Array<Blocks>,
  ) => string;
  [name: string]: any;
};

export declare const Blocks: {
  /** The blocks of several packages as one. When two blocks name the same
   * `:::` block or kind, the later blocks win. Their shortcuts come first. */
  merge: (all: Array<Blocks>) => Blocks;
  /** The editor's shortcuts: the blocks' own, then their `:::` blocks, the
   * markdown shortcuts and their callouts. The first that answers wins. */
  shortcuts: (blocks: Blocks) => Array<ShortcutFn>;
  [name: string]: any;
};

export declare const Shortcut: {
  /** The markdown shortcuts, in order: heading, item, task, fence, table,
   * bar, bold, italic, code. */
  markdown: Array<ShortcutFn>;
  /** `:::` and a name of `colons` make a display block of its format. */
  colon: (colons: Record<string, string>) => ShortcutFn;
  /** `:::`, one of `kinds` and a space make a callout's start. */
  callout: (kinds: Array<string>) => ShortcutFn;
  [name: string]: any;
};

export declare const Storage: {
  /** A section as the document the model edits. */
  read: (section: Section) => Doc;
  /** A document as the section stored under `id`. */
  write: (doc: Doc, id: Id) => Section;
  commit: (storage: SectionStorage, id: Id, doc: Doc) => void;
  [name: string]: any;
};

/** The answer of a three-way merge of one entry: the merged value, or a
 * conflict. */
export type Merged<V> = { TAG: "Merged"; _0: V } | "Conflict";

/** The merges of one entry that both sides changed: the row of a block, an
 * atom, and the row of a use. */
export type MergeEntries = {
  text: (original: string, local: string, remote: string) => Merged<string>;
  atom: (original: SectionAtom, local: SectionAtom, remote: SectionAtom) => Merged<SectionAtom>;
  use: (original: string, local: string, remote: string) => Merged<string>;
};

export declare const Merger: {
  /** A side that changed alone wins, and the same change on both sides
   * agrees. */
  whole: <V>(original: V, local: V, remote: V) => Merged<V>;
  /** A text merged by its words: two changes that do not overlap both
   * land, and overlapping changes conflict. */
  text: (original: string, local: string, remote: string) => Merged<string>;
  /** The entry merges with no rule to read an atom: a block by `text`, an
   * atom and a use whole. */
  plain: MergeEntries;
  /** The default three-way merge of a section. The blocks, the atoms and
   * the uses merge by key. The remote order stands, and an entry only the
   * local holds goes after the entry it followed there. An entry both
   * sides changed goes to its merge in `entries`, and the local entry
   * stays on a conflict. An entry one side changed and the other removed
   * is kept. */
  section: (base: Section, local: Section, remote: Section, entries?: MergeEntries) => Section;
  [name: string]: any;
};

/** What changed from one section to another, for a store that keeps a
 * section entry by entry. */
export type SectionChanges = {
  /** The blocks that are new or whose row changed, in the section's order. */
  blocks: Array<[Id, string]>;
  /** The ids of the blocks the section no longer holds. */
  removed: Array<Id>;
  /** The ids of the section's blocks, in order. */
  order: Array<Id>;
  atoms: Array<SectionAtom>;
  removedAtoms: Array<Id>;
  uses: Array<[string, string]>;
  /** The keys of the uses the section no longer holds. */
  removedUses: Array<string>;
};

export declare const Typed: {
  /** The changes that turn `base` into `next`. */
  changes: (base: Section, next: Section) => SectionChanges;
  [name: string]: any;
};

/** What reads and writes the text between the two `---` lines of a
 * frontmatter. `over` is the text as it was, so an encoder can keep what
 * the value does not say, such as a comment. */
export type FrontmatterEncoder = {
  read: (text: string) => unknown | undefined;
  write: (value: unknown, over: string) => string;
};

export declare const Frontmatter: {
  /** The encoder of a frontmatter written as JSON. */
  json: FrontmatterEncoder;
  /** The value of a frontmatter, as `Page.read` gives it in `front`: a
   * map, or nothing. */
  read: (front: string, encoder: FrontmatterEncoder) => Record<string, unknown> | undefined;
  /** The frontmatter with a new value. An empty one gets its fences and an
   * empty line under them. */
  write: (front: string, encoder: FrontmatterEncoder, value: Record<string, unknown>) => string;
  [name: string]: any;
};
