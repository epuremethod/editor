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
