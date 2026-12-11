# Repository Guidelines

See [README.md](README.md) for the catalog overview, import instructions, and model limitations.

## Generation

- Run `IKEA/generate-ikea-models.ps1` from PowerShell to rebuild the catalog. It recursively discovers files named exactly `generate.ps1`, sorts them by path, and stops on failure. Do not add providers to a hard-coded master list.
- Each provider folder owns `generate.ps1` and `model.json`. The master does not create provider folders; generation defaults to `$PSScriptRoot`.
- Family providers use `_shared/generate-family-model.ps1`; detailed providers use `_shared/read-provider-json.ps1`. Keep product dimensions, materials, and variants in the provider JSON; keep shared geometry behavior in the shared renderer.
- Detailed providers may have provider-specific geometry code. Preserve their local JSON schema and any renderer helpers when changing configuration loading.

## Validation

- For an isolated provider check, pass a temporary directory with `-OutputDirectory` and verify its expected DAE count and texture references.
- For a full rebuild check, copy `IKEA` and `_shared` as sibling folders into a temporary directory and run the master there. This avoids creating generated outputs in the working tree.
- Generated `.dae`, `textures/`, and `recursive-sources.txt` outputs are ignored by Git. Keep scripts and `model.json` inputs versioned; do not broaden ignore rules to source data.
- The generators use PowerShell and several use `System.Drawing`; Windows PowerShell 5.1 on Windows is the verified environment. Cross-platform support is not established.

## Refactoring Caution

When moving inline model data into JSON, preserve neighboring helper functions: a previous KALLAX refactor removed `New-FinishTexture` along with the data block. Parse the script and run the affected provider before running the full master.