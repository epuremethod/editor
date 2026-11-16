import type { ReactElement } from "react";

/** Where the caret goes in a block: "start", "end", or an offset. */
export type At = "start" | "end" | number;

/** What a `Block` exposes through its `ref`. */
export type BlockHandle = { focus: (at: At) => void };

/** The props of a `Block`: one line of markdown edited in place. The
 * shortcuts are `@epure/editor`'s. */
export type BlockProps = {
  markdown: string;
  onChange: (markdown: string) => void;
  onEnter?: (halves: unknown) => void;
  onBackspaceAtStart?: () => void;
  onLeave?: () => void;
  shortcuts?: Array<(typed: any) => any>;
  tag?: "span" | "p" | "li" | "h3";
  ref?: { current: BlockHandle | null };
};

export declare const Block: {
  /** The id of the one block a `Block` edits. */
  id: string;
  /** A DOM id prefix made from `React.useId()`. */
  prefixOf: (raw: string) => string;
  make: (props: BlockProps) => ReactElement;
  [name: string]: any;
};

/** A rule tells the view how to draw and edit the atoms of one format. Its
 * shape is ReScript's: build it with `Rule.make`. */
export declare const Rule: {
  make: (rule: { data: any; view: any }) => any;
  [name: string]: any;
};

/** The editor's view. `View.make` is the React component that edits the
 * sections of a storage; its props are ReScript's labeled arguments. */
export declare const View: {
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

/** What a host knows about its markdown text. It is read once, when the
 * field mounts. `kinds` are its callout kinds with their labels, `blocks`
 * its own `:::` blocks by name, `formats` and `notations` the forms of its
 * atoms in the text. */
export type MarkdownOptions = {
  kinds?: Array<[kind: string, label: string]>;
  blocks?: Record<string, string>;
  formats?: Array<string>;
  notations?: Array<{ format: string; start: string; end: string; block?: boolean }>;
  rules?: Record<string, any>;
  shortcuts?: Array<(typed: any) => any>;
};

/** The props of a `MarkdownField`: one markdown text edited in place. A new
 * `markdown` replaces the content. `onChange` gives the whole text, only
 * when it differs from the last text given or received, after `pause`
 * milliseconds without an edit (300 by default). */
export type MarkdownFieldProps = {
  markdown: string;
  onChange: (markdown: string) => void;
  options?: MarkdownOptions;
  pause?: number;
};

export declare const MarkdownField: {
  make: (props: MarkdownFieldProps) => ReactElement;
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
 * host passes no merge; `text` replaces the editor's merge of a text. */
export type SectionEditorProps<Version> = {
  section: Section;
  version: Version;
  onUpdate: (section: Section, over: Version) => void;
  pause?: number;
  rules?: Record<string, any>;
  text?: TextMerge;
  conflicts?: Array<SectionConflict>;
  onDone?: () => void;
  shortcuts?: Array<(typed: any) => any>;
  mint?: () => string;
  mintAtom?: () => string;
  paste?: (file: File) => { format: string; value: unknown; uses: Array<[string, string]> } | undefined;
  editable?: boolean;
  paneAt?: Element;
  prefix?: string;
  kinds?: Array<[kind: string, label: string]>;
  removable?: Array<string>;
  opaque?: Record<string, string>;
  ref?: { current: SectionEditorHandle | null };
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
    rules?: Record<string, any>,
    text?: TextMerge,
    shortcuts?: Array<(typed: any) => any>,
  ) => SyncHandle<Version>;
  [name: string]: any;
};
