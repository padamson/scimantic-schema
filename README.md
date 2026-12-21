# scimantic-schema

A minimal domain ontology for representing the scientific method as
provenance chains, authored as a [LinkML](https://linkml.io) schema.

## Status

Pre-1.0. The LinkML schema at [schema/scimantic.yaml](schema/scimantic.yaml)
is the single authoritative source; OWL/SHACL/types/JSON Schema/HTML outputs
are all generated downstream by [panschema](https://github.com/padamson/panschema).
This repo is panschema's flagship dogfood case — expect the schema, the
generators, and the layout to co-evolve in lockstep until 1.0 (and beyond).

## Layout

```
schema/
  scimantic.yaml          # source of truth (LinkML)
book/                     # mdbook documenting the v0.3.0 rebuild
scripts/
  dev.sh                  # local hot-reload preview (book + versioned schema docs)
  rebuild.sh              # one-shot rebuild (mirrors CI)
panschema-publish.toml    # panschema's release + publish manifest
.github/
  dependabot.yml          # weekly, grouped action bumps (one PR, merged by hand)
  workflows/
    docs.yml              # builds book + versioned schema docs; deploys to Pages
```

## Versioning

The schema's `version:` field is the source of truth. Release tags
match the version (e.g. `v0.2.0` ↔ `version: 0.2.0`). Between
releases, the version field carries a `-dev` suffix (e.g.,
`0.3.0-dev` while v0.3.0 is being rebuilt).

## What's in here

The schema models the scientific method as provenance chains —
questions, hypotheses, evidence, conclusions, and the acts that
connect them.

The canonical "what's in the schema today" reference is the rendered
class graph at [`/schema/current/`](https://padamson.github.io/scimantic-schema/schema/current/).
For the design rationale and chapter-by-chapter rebuild journey, see
the [book](https://padamson.github.io/scimantic-schema/) at the site
root.

> **v0.3.0 is a ground-up rebuild in progress.** v0.1.0 grounded the
> schema in PROV-O; v0.2.0 attempted to retrofit BFO/CCO grounding
> onto the PROV-derived structure; v0.3.0 starts fresh, applying Noy
> & McGuinness's *Ontology Development 101* (adapted to LinkML) from
> Step 1. The book documents the rebuild; the schema on `main` is
> currently a minimal stub being populated chapter by chapter. The
> last released class graph is at
> [`/schema/v0.2.0/`](https://padamson.github.io/scimantic-schema/schema/v0.2.0/).

## Authoring

The combined book + versioned schema docs run locally via:

```bash
./scripts/dev.sh
# → http://localhost:8000/
```

This builds the book at `/` and panschema-published versioned schema
docs at `/schema/{v0.1.0,v0.2.0,main,current}/`, serves the combined
site over HTTP, and rebuilds on any save in `schema/`, `data/`, or
`book/`.

### Install once

```bash
# Schema + book tooling (pinned to match CI)
cargo install wasm-pack --version 0.15.1 --locked   # build prerequisite for panschema
cargo install --git https://github.com/padamson/panschema panschema --locked
cargo install mdbook-listings --version 0.4.0 --locked
cargo install --git https://github.com/padamson/mdbook-admonish \
  --branch feat/mdbook-0.5-compat --locked
cargo install mdbook --version 0.5.4 --locked
cargo install watchexec-cli --locked   # required by scripts/dev.sh

# Optional: in-browser auto-reload (otherwise refresh manually after each rebuild)
npm install -g live-server
```

### Other formats

panschema can also emit `ttl`, `jsonld`, `rdfxml`, `ntriples` via
`--format <fmt>`. See `panschema generate --help`.

## Dogfooding the tooling

This repo exercises [panschema](https://github.com/padamson/panschema),
`mdbook-listings`, and the `mdbook-admonish` fork. The scripts call each
producer by name and resolve it through `$PATH`, the same contract CI
uses, and every rebuild prints the binary that answered and its version,
which is what exposes a stale install. They never build a producer: you
build it in its own checkout.

### Using local debug builds

To have the scripts, `mdbook`'s preprocessors, the pre-commit hooks, and
your shell all run your local debug builds, put each producer's
`target/debug` on `PATH`. An alias is not enough. It reaches only the
commands you type, while `mdbook build` spawns `mdbook-listings` and
`mdbook-admonish` itself and reads `PATH`.

```zsh
# ~/.zshrc
export PRODUCER_ROOT="/path/to/producers"   # wherever you cloned them
for p in panschema mdbook-listings mdbook-admonish; do
  d="$PRODUCER_ROOT/$p/target/debug"
  [[ -d $d ]] || continue
  (( ${path[(Ie)$d]} )) && continue   # already on PATH
  i=${path[(ie)$HOME/.cargo/bin]}     # one past the end if absent
  path[i,i-1]=("$d")                  # insert just ahead of ~/.cargo/bin
done
```

The directories go just ahead of `~/.cargo/bin` rather than at the front,
because a producer workspace builds other binaries into the same directory
and one with a common name would shadow a system command. So the loop has
to come after whatever puts `~/.cargo/bin` on `PATH` (a
`. "$HOME/.cargo/env"` line, say); run before it, the directories land at
the end of `PATH`. panschema's `target/debug` holds `mdbook-panschema`
too. If a `cargo install`ed copy of a producer is still in
`~/.cargo/bin`, a missing debug build silently falls through to it;
uninstall it to make that fail loudly instead. To check what a script will
see, ask a non-interactive shell:

```bash
bash -c 'for t in panschema mdbook-panschema mdbook-listings mdbook-admonish; do command -v $t; $t --version; done'
```

CI installs `panschema` and the `mdbook-admonish` fork from their branch
tips, and pins `mdbook-listings` to its crates.io release in
[`.github/workflows/docs.yml`](.github/workflows/docs.yml).

### Seams for external tooling

`scripts/dev.sh` honors two optional environment variables, so a wrapper
that manages producer binaries can drive the loop without the repo
knowing about it:

- **`DEV_WATCH_EXTRA`** — space-separated extra paths to watch; edits
  there trigger a rebuild like any watched source. Never hand it a
  directory containing build output (a `target/`), which would loop the
  watcher.
- **`REBUILD_CMD`** — what to run on each change (default
  `scripts/rebuild.sh`). A wrapper that resolves producer binaries can
  point this back through itself so every cycle re-resolves — that is
  how edit-producer → site-rebuilds loops are wired.

> **panschema wasm note:** editing `panschema-viz/src` (the graph viz) does
> not rebuild the embedded wasm via `cargo build` — `build.rs` only runs
> `wasm-pack` when `panschema-viz/pkg/` is missing. Rebuild it with
> `wasm-pack build` in `panschema-viz`, or `rm -rf panschema-viz/pkg`.

## Related work

This schema is consumed by:

- [scimantic-extension](https://github.com/padamson/scimantic-extension) — VS Code extension and runtime
- [t2t](https://github.com/padamson/t2t) — book-and-app project on building a "trunk-to-theory" knowledge system

Both will consume tagged versions of this repo via [panschema](https://github.com/padamson/panschema) including projecting the schema into whatever target format
they need (e.g., Rust types).

## License

[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) — see [LICENSE](LICENSE).
