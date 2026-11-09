// An R-tree of boxes: for a zone, it finds the boxes that touch it, and it
// does not look at every box. Pure data: a node holds up to `most` entries.

type box = Ink.bounds

type rec node<'a> = {
  mutable bounds: box,
  mutable items: array<item<'a>>,
  mutable nodes: array<node<'a>>,
  leaf: bool,
}
and item<'a> = {box: box, value: 'a}

type t<'a> = {mutable root: node<'a>}

let most = 9

let none: box = Ink.empty

let union = (a: box, b: box): box => {
  left: Math.min(a.left, b.left),
  top: Math.min(a.top, b.top),
  right: Math.max(a.right, b.right),
  bottom: Math.max(a.bottom, b.bottom),
}

let area = (box: box) => (box.right -. box.left) *. (box.bottom -. box.top)

let touches = (a: box, b: box) =>
  a.left <= b.right && b.left <= a.right && a.top <= b.bottom && b.top <= a.bottom

let make = (): t<'a> => {root: {bounds: none, items: [], nodes: [], leaf: true}}

let reshapes = (node: node<'a>) =>
  node.bounds = if node.leaf {
    node.items->Array.reduce(none, (bounds, item) => union(bounds, item.box))
  } else {
    node.nodes->Array.reduce(none, (bounds, child) => union(bounds, child.bounds))
  }

let enlargement = (node: node<'a>, box: box) => area(union(node.bounds, box)) -. area(node.bounds)

/** Splits a list in two along the axis where its boxes are most spread. */
let splitBy = (list, boxOf: _ => box) => {
  let boxes = list->Array.reduce(none, (bounds, one) => union(bounds, boxOf(one)))
  let horizontal = boxes.right -. boxes.left >= boxes.bottom -. boxes.top
  let center = (one: box) => horizontal ? one.left +. one.right : one.top +. one.bottom
  let sorted = list->Array.toSorted((a, b) => Float.compare(center(boxOf(a)), center(boxOf(b))))
  let half = sorted->Array.length / 2
  (sorted->Array.slice(~start=0, ~end=half), sorted->Array.slice(~start=half))
}

/** Adds the item below a node, and answers the new sibling if the node split. */
let rec adds = (node: node<'a>, item: item<'a>): option<node<'a>> => {
  node.bounds = union(node.bounds, item.box)
  if node.leaf {
    node.items->Array.push(item)
    if node.items->Array.length > most {
      let (a, b) = node.items->splitBy(one => one.box)
      node.items = a
      reshapes(node)
      let other = {bounds: none, items: b, nodes: [], leaf: true}
      reshapes(other)
      Some(other)
    } else {
      None
    }
  } else {
    let best = node.nodes->Array.reduce(None, (best, child) =>
      switch best {
      | Some(chosen) if enlargement(chosen, item.box) <= enlargement(child, item.box) => best
      | _ => Some(child)
      }
    )
    switch best {
    | None => None
    | Some(child) =>
      switch adds(child, item) {
      | None => None
      | Some(sibling) => {
          node.nodes->Array.push(sibling)
          if node.nodes->Array.length > most {
            let (a, b) = node.nodes->splitBy(one => one.bounds)
            node.nodes = a
            reshapes(node)
            let other = {bounds: none, items: [], nodes: b, leaf: false}
            reshapes(other)
            Some(other)
          } else {
            None
          }
        }
      }
    }
  }
}

let insert = (tree: t<'a>, box: box, value: 'a) =>
  switch adds(tree.root, {box, value}) {
  | None => ()
  | Some(sibling) => {
      let root = {bounds: none, items: [], nodes: [tree.root, sibling], leaf: false}
      reshapes(root)
      tree.root = root
    }
  }

/** Removes the item with this box and value, if it is there: an empty node
 * goes away. */
let remove = (tree: t<'a>, box: box, value: 'a) => {
  let rec removes = (node: node<'a>) =>
    touches(node.bounds, box) &&
    if node.leaf {
      switch node.items->Array.findIndex(one => one.value === value) {
      | -1 => false
      | index => {
          node.items->Array.splice(~start=index, ~remove=1, ~insert=[])
          reshapes(node)
          true
        }
      }
    } else {
      let found = node.nodes->Array.some(removes)
      if found {
        node.nodes = node.nodes->Array.filter(child => !(child.leaf ? child.items == [] : child.nodes == []))
        reshapes(node)
      }
      found
    }
  ignore(removes(tree.root))
  if !tree.root.leaf {
    switch tree.root.nodes {
    | [] => tree.root = {bounds: none, items: [], nodes: [], leaf: true}
    | [only] => tree.root = only
    | _ => ()
    }
  }
}

/** The values whose boxes touch the zone. */
let search = (tree: t<'a>, zone: box) => {
  let found = []
  let rec walks = (node: node<'a>) =>
    if touches(node.bounds, zone) {
      if node.leaf {
        node.items->Array.forEach(item =>
          if touches(item.box, zone) {
            found->Array.push(item.value)
          }
        )
      } else {
        node.nodes->Array.forEach(walks)
      }
    }
  walks(tree.root)
  found
}
