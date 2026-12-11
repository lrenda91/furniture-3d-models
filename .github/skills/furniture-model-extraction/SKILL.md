---
name: furniture-model-extraction
description: "Inspect manufacturer product or category URLs, record evidence, and create reproducible furniture metadata and COLLADA generators."
argument-hint: "Manufacturer product or category URL"
---

# Furniture Model Extraction

Use this workflow for extracting furniture products and variants from manufacturer pages and producing reproducible COLLADA models. Read the root `AGENTS.md`, `_shared/model.schema.json`, and `_shared/model.example.json` first.

## Browser and scope

1. Require a working integrated browser with rendered-page reading, image or screenshot inspection, and interaction for page controls. Open or reuse the requested URL and actually inspect the target before making project changes. If a capability or page access is missing, stop and report it; do not fall back to text-only fetching or bypass access restrictions.
2. Identify the manufacturer and category from the inspected page. Select the corresponding root manufacturer folder and existing category conventions, such as `IKEA/<category>/<provider>/`. Ask the user when identity, category, destination, or scope is ambiguous. For a category, identify and report incomplete pagination, inaccessible products, and skipped variants.
3. Before changing an existing provider, inspect its current `model.json` and `generate.ps1`. Preserve existing formats and models unless an explicit migration is requested. Do not overwrite an incompatible `model.json`; stop and explain the conflict. Do not add a provider to a hard-coded master list.

## Extract metadata

1. Inspect available descriptions, dimensions, materials, variant controls, product images, carousels, and focused detail views. Record each scanned product, category, document, and image URL and access status in the metadata. Distinguish variants actually observed from possible combinations.
2. Use canonical `model.json` for a new compatible provider. Record measurements in millimetres, source evidence, observed versus inferred claims, and unknown values. Use the existing schema's geometry forms and recipe-specific `customization` object without inventing unsupported detail. Create geometry from the available evidence and report limitations; unknown measurements or geometry do not by themselves invalidate metadata.
3. Reference source assets only when needed to reproduce the model offline and permitted to retain. Store versioned assets outside ignored `textures/` directories; generated textures and `.dae` files are outputs. Use paths relative to `model.json` and never put credentials or session data in metadata.
4. From the repository root, run `npm run validate:metadata -- <path-to-model.json>` after writing the metadata and required assets. If dependencies are missing, install them with `npm ci` and rerun. Fix schema and missing-asset errors, rerun validation, and stop if it cannot pass. This validator does not verify claims, recipe support, or source reachability.

## Generate and verify

1. Treat generation as a separate step after metadata validation. Existing generators do not yet read the canonical schema: implement the new provider's `generate.ps1` to consume its canonical `model.json` and free-form customization, reusing `_shared` helpers where they actually fit. Use PowerShell 5.1 and built-in .NET APIs where practical; do not introduce a DAE or browser dependency without a concrete need. Never replace a detailed model with generic geometry silently.
2. Preserve the existing provider interface: default `-OutputDirectory` to `$PSScriptRoot`, support a temporary output directory, and generate all supported variants deterministically. Keep source metadata and scripts versioned; leave generated DAE and textures ignored. Use evidence-backed dimensions, geometry, and materials, and state what is approximated or omitted.
3. Parse the PowerShell script, then run the provider with `-OutputDirectory` pointing to an existing temporary directory. Verify the expected number of DAE files, XML parsing, and that relative image references resolve to generated textures. Report any import or visual checks not performed. For a full rebuild check, copy `IKEA` and `_shared` as sibling folders into a temporary directory before running the master.
4. Report the product and sources inspected, files created or changed, models generated, validation performed, and unavailable or inferred details. Do not claim that a schema-valid model is an accurate reconstruction or that a model was imported without checking it.