# Writer

A personal alternative to Obsidian. The interesting question is how little
software I need between writing a thought and finding it again six months
later. Keep the vault readable with Neovim, ripgrep and Git even if Writer
disappears.

## What I want to try first

Open a copy of my existing Markdown vault. Find a note by a partial title,
follow a wiki link, see the paragraphs that link back to it, and open the
right line in Neovim. Try the same flow from a terminal and the future
Desktop picker. Writer should also work independently of Desktop.

Start with a read-only index. The first useful commands might be `writer find`,
`writer open`, `writer backlinks` and `writer today`. Let the picker return a
stable choice even when two directories have a note called “Ideas”. Show
ambiguous and unresolved links instead of silently choosing a file.

## Architecture worth exploring

- **Vault.** Markdown and attachments are authoritative. Preserve filenames,
  front matter, unfamiliar syntax and existing links. Support heading links,
  aliases and embeds incrementally. Treat Typst as an optional document format.
- **Core.** Zero external dependencies, `#![no_std]`, no `alloc`, no unsafe
  Rust. Scan borrowed UTF-8 chunks and emit tokens, links, source spans and
  search scores into caller-owned buffers. Carry partial-token state across
  chunks. Return explicit capacity errors or resume positions. Include cases
  where a multibyte character, code fence or link crosses a chunk boundary.
- **Host.** Own files, memory, editor buffers, undo history, cursors, tasks
  and change notifications. Give the core stable document IDs and revision
  numbers. Discard results for stale revisions.
- **Adapters.** Wrap only the needed system shared libraries in local Rust
  crates. Keep raw FFI and safe ownership wrappers separate. Start with a
  file scan and measure before adding SQLite through its C API. If needed,
  use [FTS5](https://www.sqlite.org/fts5.html) for text and a separate edge
  table for backlinks. Deleting the index should cost only a rescan.
- **Interface.** Begin with Neovim for editing and a keyboard-driven reader.
  Explore a native split view, command palette, typography and live preview
  once navigation is good enough to use daily.

## Can I reload Writer while typing?

The host keeps the document and every unsaved edit. A renderer receives an
immutable revision and returns drawing commands. A parser returns spans and
links. Neither component owns the only copy of a note.

Try changing the preview renderer with a document open and the cursor in
the middle of an unsaved paragraph. Load the candidate alongside the current
version, validate it on a snapshot, then swap at a frame boundary. Preserve
selection, scroll anchor and undo history. Keep the old component if validation
fails. A parser change invalidates derived data. Build a replacement index
in the background and publish it only when complete.

Use the [Desktop reload contract](../desktop/PLAN.md#reload-contract) for
trusted native components. Separate processes are a better fit for experimental
renderers that could crash. Reload colors and shortcuts as data. Keep file
writes, recovery and schema migrations outside replaceable code.

## Milestones and open questions

1. **Read.** Navigate a representative vault without modifying it. Check
   duplicate titles, broken links, Unicode, links inside code and external edits.
2. **Write.** Add capture, daily notes and templates. Detect concurrent edits,
   save atomically and recover interrupted writes. Never silently overwrite a
   newer file. Preview link edits before renaming a note.
3. **Preview.** Explore Markdown, math and Typst. Can source positions keep
   the preview aligned with Neovim? Is a built-in editor actually useful?
4. **Research.** Try PDF references and annotations stored as sidecars with
   page and text anchors. Explore a local graph only if it answers questions
   the backlinks view cannot.
5. **Measure.** Compare startup, search latency, idle memory, indexing time
   and dependency closure on the netbook. Decide whether persistent indexing
   earns its complexity.

Keep the first sources here alongside a future `package.nix`. Let the NixOS
module select Writer and the user's vault separately. Avoid embedding vault
contents in the Nix store. Share libraries with Desktop only after both
projects have demonstrated the same need.
