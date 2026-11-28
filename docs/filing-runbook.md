# Filing with the ERCs repository

The specification is filed as a pull request against `ethereum/ERCs`. The pull request contains the specification and its assets and nothing else. Until an editor assigns a number, the files carry the placeholder 9999.

## What is filed

`python3 scripts/make-filing-package.py` checks the specification against the files it quotes and writes the package to `ercs-pr-package/`:

| Path in the ERCs repository | Content | Files |
| --- | --- | --- |
| `ERCS/erc-9999.md` | The specification | 1 |
| `assets/erc-9999/contracts/` | Reference registries, the manifest library, the Baseline class table and errors | 6 |
| `assets/erc-9999/contracts/interfaces/` | Types and the four interfaces | 5 |
| `assets/erc-9999/contracts/adapters/` | Adapters for ERC-8419, ERC-8468 and ERC-8490 | 3 |
| `assets/erc-9999/contracts/examples/` | The example consumer | 1 |
| `assets/erc-9999/schemas/` | JSON Schemas of the six documents | 6 |
| `assets/erc-9999/examples/` | Documents of the worked cases | 22 |
| `assets/erc-9999/vectors/` | Test vectors | 6 |
| `assets/erc-9999/reference-mapping.json` | Informative mapping of published ERCs | 1 |

Fifty-one files. Tests, the vendored reference registries, scripts and tools stay in this repository and are not filed.

The script refuses to write the package when an interface quoted in the specification differs from its file, when the class table of the specification differs from the vectors, when a quoted identifier or hash is in no vector file, when an asset is not linked or a link does not resolve, or when a file is empty or not plain ASCII.

## Order of steps

1. **Repository.** Create the public repository and upload this package through the web interface. The package has no dotfile in a subdirectory; `.gitignore` is at the root.
2. **Discussion topic.** Open a topic on Ethereum Magicians in the category ERCs with the title and text of [magicians-post.md](magicians-post.md).
3. **Discussion link.** Run `python3 scripts/make-filing-package.py --discussions-to <link of the topic>`. It rewrites `ercs-pr-package/` with the link in the `discussions-to` line. Put the same line into `ERCS/erc-9999.md` of the repository. Since 0.1.1 the specification carries the link of the topic.
4. **Branch.** In your fork of `ethereum/ERCs`, bring `master` up to date with upstream (Sync fork), then create the branch `add-erc-ai-cell-completeness` from `master`. Do not reuse a branch of another proposal and do not commit to the fork's `master`.
5. **Upload.** In that branch choose Add file, Upload files, and drop the two folders `ERCS` and `assets` from `ercs-pr-package/`. Commit to the branch with the message `Add ERC: AI Cell Completeness Framework`.
6. **Pull request.** Open a pull request from the branch to `ethereum/ERCs` `master`.

    Title:

    ```text
    Add ERC: AI Cell Completeness Framework
    ```

    Description:

    ```text
    Adds a draft ERC, AI Cell Completeness Framework (ACCF): a verifiable, expiring state
    of AI units across infrastructure, protocol and economic conditions, with rules for how
    it survives derivation, migration, succession, repair, upgrade and composition.

    - Specification: ERCS/erc-9999.md (placeholder number)
    - Assets: interfaces and reference implementation, JSON Schemas of the documents,
      example documents of the worked cases and test vectors
    - Requires ERC-165 and ERC-6372. Twelve published ERCs are referenced in the Rationale
      as an informative mapping; none is a dependency.
    - Discussion: <link of the topic>
    - Reference repository with 113 tests:
      https://github.com/garyyang-finchip/ai-cell-completeness
    ```

    The current description is in [Pull request description](#pull-request-description), unindented, ready to paste.

7. **Checks.** The pull request runs the ERCs validator, the Markdown linter, the spell checker and the link checker. The specification passes the first three locally with the configuration of the ERCs repository at commit `f41b964`; the link checker needs the pull request itself.
8. **After the pull request exists.** Add its link to the first post of the discussion topic and to the README of this repository.

## Pull request description

The pull request is [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237). Its description, as of 0.1.1, to paste in place of the earlier one (Edit on the first comment of the pull request):

```text
Adds a draft ERC, AI Cell Completeness Framework (ACCF): a verifiable, expiring state
of AI units across infrastructure, protocol and economic conditions, with rules for how
it survives derivation, migration, succession, repair, upgrade and composition.

- Specification: ERCS/erc-9999.md (placeholder number)
- Assets: interfaces and reference implementation, JSON Schemas of the documents,
  example documents of the worked cases and test vectors
- Requires ERC-165 and ERC-6372. Twelve published ERCs are referenced in the Rationale
  as an informative mapping; none is a dependency.
- Discussion: https://ethereum-magicians.org/t/draft-erc-ai-cell-completeness-framework-accf-a-verifiable-expiring-state-of-ai-units-across-infrastructure-protocol-and-economic-conditions-with-rules-for-how-it-survives-change/30539
- Reference repository with 126 tests:
  https://github.com/garyyang-finchip/ai-cell-completeness

Revision 0.1.1: issuance binds the assessed state; transitions need the scope of every
change; membership declarations are kept; the authorization configuration is versioned
apart from the controller; rollbacks revive no conclusion; adapter calls are isolated.
```

## Updating the pull request with a revision

A revision is uploaded to the same branch, `add-erc-ai-cell-completeness`, as the files that changed:

1. In the branch, open each folder of the delta and choose Add file, Upload files; drop the changed and added files at the same paths. Files listed as deleted are removed one by one with the delete action of the file view.
2. Commit to the branch with a message that names the revision, for example `Revision 0.1.1`.
3. The pull request picks up the commit and runs the checks again.

## When the number is assigned

An editor assigns the number in a review comment on the specification file. Then, with `<N>` the assigned number:

1. Run `python3 scripts/make-filing-package.py --number <N> --discussions-to <link>`.
2. In the pull request branch, delete `ERCS/erc-9999.md` and `assets/erc-9999/` and upload `ERCS/erc-<N>.md` and `assets/erc-<N>/` from the regenerated package.
3. Rename the discussion topic to `ERC-<N>: AI Cell Completeness Framework (ACCF)` and point `discussions-to` at the retitled link.
4. When the checks are green, answer inside the editor's review conversation and resolve it. Leave the pull request title as `Add ERC: AI Cell Completeness Framework`.
5. In this repository, rename `ERCS/erc-9999.md` and `assets/erc-9999/` to the assigned number and replace `erc-9999` and `eip-9999` in the paths used by `foundry.toml`, the tests, the scripts, the tools and the schema identifiers. Document commitments, identifiers and vectors do not depend on the number, so evidence recorded on chain stays valid; confirm with `node tools/accf.mjs check` and `forge test`.

A new ERC file is merged only after one approving review from an ERC editor; the review bot requests it and merges automatically once it is given and the checks pass.
