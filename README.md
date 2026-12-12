# Furniture 3D Models

Extract furniture information from product or category pages and create
reproducible COLLADA models for Sweet Home 3D.
Models are simplified reconstructions, not official CAD files or
construction drawings. Unless stated otherwise, textures and materials are
procedural and indicative; small hardware and internal details may be omitted.

## Extracting a model

Open this repository in VS Code, select **Model Extractor** in the chat agent
picker, and give it a product or category URL. For example:

```text
Extract this furniture product: https://example.com/products/furniture
```

The agent inspects the rendered page, product images, available specifications,
and variants, then records source evidence and creates supported models. It
validates canonical metadata before implementing and running a provider-specific
PowerShell generator. It reports unknowns, approximations, and any inaccessible
products or variants. A category URL may produce multiple products; specify a
narrower scope in the prompt when needed.

The agent requires an integrated browser capable of reading rendered pages,
inspecting images, and interacting with page controls. It stops if those
capabilities or access to the target page are unavailable; it does not bypass
access restrictions. The site must provide enough accessible information for
the requested model. Node.js and the installed npm dependencies are required
for metadata validation, and Windows PowerShell 5.1 is the verified environment
for generation. The agent and skill are instructions, not a guarantee of source
access or model fidelity.

## Repository structure

Each manufacturer or source has a root folder, with product-type categories and
provider folders beneath it. Each provider contains its model data and generator.
For example:

```text
IKEA/
	generate-ikea-models.ps1
	bookcases_shelves/
		billy/
			model.json
			generate.ps1
Deghi/
	tables_chairs/
		barker/
			model.json
			generate.ps1
_shared/
	model.schema.json
```

Deghi is the seller for these examples; the product manufacturer may be unknown.
Generated DAE files and textures are outputs rather than versioned inputs.

## Importing

In Sweet Home 3D, choose **Furniture > Import furniture**, select a `.dae` file,
and keep the reported dimensions. Keep each `textures` folder beside its model
files. For catalogs with per-model subfolders, preserve the original folder layout
so that material references continue to resolve.

## Regenerating models

To regenerate one manufacturer's catalog, run its root-level generation script
when available. For example, from the repository root in PowerShell:

```powershell
.\IKEA\generate-ikea-models.ps1
```

The IKEA script recursively discovers `generate.ps1` files under `IKEA`, sorts
them by path, and stops on the first error. It does not create provider folders
or discover other manufacturers. Deghi does not currently have a root-level
generation script; run its individual providers instead:

```powershell
.\Deghi\tables_chairs\barker\generate.ps1
```

Individual IKEA providers can also be generated directly, for example:

```powershell
.\IKEA\bookcases_shelves\billy\generate.ps1
```

Family-model JSON is rendered by the shared engine in `_shared`.

## Canonical metadata

`_shared/model.schema.json` defines the version 1.0.0 canonical
metadata format; `_shared/model.example.json` illustrates it with fictional
data and placeholder URLs. New compatible providers use this format; older
providers may use their own schemas. It records scanned URLs, explicit variants, dimensions in millimetres,
materials, geometry, evidence, and extraction warnings. Mesh and texture asset
paths are forward-slash paths relative to the metadata file and must refer to
versioned inputs, not ignored generated outputs. Geometry uses millimetres and a
Y-up coordinate system; rotations are in degrees. Missing dimensions and unknown
geometry are valid metadata states; the creation prompt should report limitations
and create the geometry that can be supported by available evidence. Recipe names
are selected by the specific generator. Parametric geometry has a free-form
`customization` object for generator-specific options; the schema checks only that
it is an object, not its keys or values. Generators must interpret only the
customization fields they support. Recipe names and generator implementations are
provider-specific and are not yet standardized.

JSON Schema checks the document structure, not whether IDs and evidence pointers
resolve or extraction claims are accurate. Run `npm install`, then
`npm run validate:metadata -- <path-to-model.json>` to validate a canonical
metadata file against the schema and confirm that explicitly referenced source assets exist.
The validator does not test URL reachability or decide which geometry can be
created. Missing or unknown details remain valid metadata; the creation prompt
should report limitations and create the supported geometry. DAE generation is
a separate step; existing providers do not need to be migrated to use the agent.

Source information for existing catalogs may be incomplete or unavailable.
Products, names, and marks belong to their respective owners; this repository is
an independent modeling project.