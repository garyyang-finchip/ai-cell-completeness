# Filing with the ERCs repository

The specification is filed as a pull request against `ethereum/ERCs`. The pull request contains the specification and its assets and nothing else. The editors assigned the number 8523 on 2026-11-29; until then the files carried the placeholder 9999.

## What is filed

`python3 scripts/make-filing-package.py` checks the specification against the files it quotes and writes the package to `ercs-pr-package/`:

| Path in the ERCs repository | Content | Files |
| --- | --- | --- |
| `ERCS/erc-8523.md` | The specification | 1 |
| `assets/erc-8523/contracts/` | Reference registries, the manifest and grant libraries, the Baseline class table and errors | 7 |
| `assets/erc-8523/contracts/interfaces/` | Types and the four interfaces | 5 |
| `assets/erc-8523/contracts/adapters/` | Adapters for ERC-8419, ERC-8468 and ERC-8490 | 3 |
| `assets/erc-8523/contracts/examples/` | The example consumer | 1 |
| `assets/erc-8523/schemas/` | JSON Schemas of the six documents | 6 |
| `assets/erc-8523/examples/` | Documents of the worked cases | 22 |
| `assets/erc-8523/vectors/` | Test vectors | 6 |
| `assets/erc-8523/reference-mapping.json` | Informative mapping of published ERCs | 1 |

Fifty-two files. Tests, the vendored reference registries, scripts and tools stay in this repository and are not filed.

The script refuses to write the package when an interface quoted in the specification differs from its file, when the class table of the specification differs from the vectors, when a quoted identifier or hash is in no vector file, when an asset is not linked or a link does not resolve, or when a file is empty or not plain ASCII.

## Order of steps

1. **Repository.** Create the public repository and upload this package through the web interface. The package has no dotfile in a subdirectory; `.gitignore` is at the root.
2. **Discussion topic.** Open a topic on Ethereum Magicians in the category ERCs with the title and text of [magicians-post.md](magicians-post.md).
3. **Discussion link.** Run `python3 scripts/make-filing-package.py --discussions-to <link of the topic>`. It rewrites `ercs-pr-package/` with the link in the `discussions-to` line. Put the same line into `ERCS/erc-8523.md` of the repository. Since 0.1.1 the specification carries the link of the topic.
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

The pull request is [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237). Its description, as of 0.1.6, to paste in place of the earlier one (Edit on the first comment of the pull request):

```text
Adds ERC-8523, AI Cell Completeness Framework (ACCF): a verifiable, expiring state
of AI units across infrastructure, protocol and economic conditions, with rules for how
it survives derivation, migration, succession, repair, upgrade and composition.

- Specification: ERCS/erc-8523.md
- Assets: interfaces and reference implementation, JSON Schemas of the documents,
  example documents of the worked cases and test vectors
- Requires ERC-165 and ERC-6372. Fifteen published ERCs are referenced in the Rationale
  as an informative mapping; none is a dependency.
- Discussion: https://ethereum-magicians.org/t/erc-8523-ai-cell-completeness-framework-accf/30539
- Reference repository with 139 tests:
  https://github.com/garyyang-finchip/ai-cell-completeness

Revision 0.1.4: a policy may limit, per requirement, how long ago a statement's
observation window may have ended (window limits), besides the age of the statement.
Revision 0.1.5: a window limit may also set a minimum duration of the window, and a
window that does not meet a limit is flagged WINDOW.
Revision 0.1.6: ERC-8434, ERC-8454 and ERC-8525, published since, join the informative
mapping.
```

## Updating the pull request with a revision

A revision is uploaded to the same branch, `add-erc-ai-cell-completeness`, as the files that changed:

1. In the branch, open each folder of the delta and choose Add file, Upload files; drop the changed and added files at the same paths. Files listed as deleted are removed one by one with the delete action of the file view.
2. Commit to the branch with a message that names the revision, for example `Revision 0.1.1`.
3. The pull request picks up the commit and runs the checks again.

## Number assignment

The editors assigned 8523 on 2026-11-29 with a comment on the pull request. Revision 0.1.2 carries the number:

1. This repository was renamed: `ERCS/erc-8523.md`, `assets/erc-8523/`, and every path in `foundry.toml`, the tests, the scripts, the tools and the schema identifiers. `scripts/make-filing-package.py` names 8523 as the number of the repository. The commitments of the profile, the policy and the statements changed with class 22, not with the number.
2. In the pull request branch, `ERCS/erc-9999.md` and the folder `assets/erc-9999/` are deleted and `ERCS/erc-8523.md` and `assets/erc-8523/` are uploaded from the package.
3. The discussion topic is renamed `ERC-8523: AI Cell Completeness Framework (ACCF)`, and `discussions-to` points at the renamed link.
4. When the checks are green, the editor's comment is answered with a quote reply on the pull request. The note was a pull request comment, not a review conversation on the file, so there is nothing to resolve. The pull request title stays `Add ERC: AI Cell Completeness Framework`.

A new ERC file is merged only after one approving review from an ERC editor; the review bot requests it and merges automatically once it is given and the checks pass.
