# IKEA 3D Furniture Models

Parametric COLLADA models for Sweet Home 3D. These are simplified reconstructions,
not official IKEA CAD files or construction drawings. Unless stated otherwise,
textures and materials are procedural and indicative; small hardware and internal
details may be omitted.

## Catalogs

### BILLY

The BILLY generator creates 125 models in `IKEA/bookcases_shelves/billy`,
including open bookcases, top units, selected OXBERG and HOGBO combinations, and
extra shelves in the finishes defined by the generator. External dimensions have
been checked; extra-shelf thickness and door and hardware details are approximate.
The catalog does not include every accessory or configuration. Keep the `textures`
folder beside the DAE files when importing them.

### KALLAX

The KALLAX catalog contains 40 COLLADA files for basic shelving in 11 sizes and
the finishes identified in IKEA product listings. The grey/wood-effect version
uses grey surfaces and light-oak front edges. Dimensions are nominal; the open
units omit backs, accessories, hardware, and construction tolerances. Inserts,
drawers, doors, desks, and TV combinations are separate products and are not
included in this catalog.

### BESTA

The BESTA generator creates 112 models in `IKEA/storage_furniture/besta`,
including sideboards, open frames, cabinets with doors or drawers, bookcases, and
display cabinets. Complete wall and TV combinations are not included as individual
models. Handles, hardware, tolerances, and some construction details are simplified.

### MITTZON

The MITTZON catalog contains 114 models: manual and electric desks in multiple
sizes and finishes, rectangular and round conference tables, a folding table, a
laptop table, carts, and desk/floor acoustic screens. Sit/stand desks are shown at
a nominal height of 74 cm; the DAE files do not animate the frames. Wiring, motors,
casters, and accessories are simplified.

### Display cabinets

The display-cabinet generator creates 71 models in `IKEA/display_cabinets/display_cabinets`,
organized by product series and model, with the available sizes and color variants
grouped together. The selection includes RUDSTA, BLALIDEN, MILSBO, FABRIKOR,
BAGGEBO, BESTA, HAUGA, HAVSTA, TONSTAD, VIHALS, IDANAS, and other glass-door
cabinets. It is a selection of standalone furniture, not an automatic import of
every item and configuration in the IKEA category. Glass, sliding doors, and
construction details are simplified.

### Other detailed models

- ALEX: one 36 x 58 x 70 cm brown-black drawer unit with five drawers and integrated pulls.
- BILLY shelving: two additional models, VITTSJO and LACK.
- BLALIDEN: one 35 x 32 x 151 cm black display cabinet with a clear door and four glass shelves.
- BESTA: 112 detailed configurations.
- Kitchen front: one indicative 3.60 x 2.10 m composition with a 70 cm-deep worktop.
- ZELMA by Deghi: 44 models across 11 furniture types and four finishes.

### Representative family models

The family generator adds 108 simplified parametric models, one per selected series,
across bathrooms, kitchens, sofas and armchairs, outdoor furniture, beds, bookcases
and shelving, storage furniture, desks and office tables, dining tables and chairs,
and office furniture. Dimensions are indicative and do not cover every SKU, finish,
or configuration. These models complement, but do not replace, the detailed series
catalogs.

### Barker by Deghi

The Barker table in `Deghi/tables_chairs/barker` has three static models for the
160, 200 and 240 cm configurations. Its height, depth and extension sizes follow
the product diagram. The crossed base and procedural oak finish are approximate;
the sliding mechanism and internal storage are omitted. The product listing
gives conflicting descriptions of the tabletop material. Deghi is the seller;
the manufacturer is not established by the inspected page.

## Importing

In Sweet Home 3D, choose **Furniture > Import furniture**, select a `.dae` file,
and keep the reported dimensions. Keep each `textures` folder beside its model
files. For catalogs with per-model subfolders, preserve the original folder layout
so that material references continue to resolve.

## Regenerating models

Run `IKEA/generate-ikea-models.ps1` from PowerShell to regenerate all current
models. The master recursively discovers `generate.ps1` files, sorts them by path,
and stops on the first error; it does not create provider folders. Every product or
provider folder owns a `generate.ps1` and `model.json`; variant catalogs use JSON
arrays for products, finishes, and combinations. Family-model JSON is rendered by
the shared engine in `_shared`.

To add a provider, add its versioned folder and `generate.ps1`; the master will
discover it automatically. Run an individual folder's `generate.ps1` to refresh
only that provider.

For the Deghi Barker table, run `Deghi/tables_chairs/barker/generate.ps1`.
The IKEA master does not discover generators outside `IKEA`.

## Canonical metadata draft

`_shared/model.schema.json` defines the proposed version 1.0.0 canonical
metadata format; `_shared/model.example.json` illustrates it with fictional
data and placeholder URLs. Existing providers and generators do not yet consume
this format. It records scanned URLs, explicit variants, dimensions in millimetres,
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
not yet standardized or connected to the existing providers.

JSON Schema checks the document structure, not whether IDs and evidence pointers
resolve or extraction claims are accurate. Run `npm install`, then
`npm run validate:metadata -- _shared/model.example.json` to validate metadata
against the schema and confirm that explicitly referenced source assets exist.
The validator does not test URL reachability or decide which geometry can be
created. Missing or unknown details remain valid metadata; the creation prompt
should report limitations and create the supported geometry. DAE generation and
migration of existing providers remain separate future work.

## Model extraction agent

Select **Model Extractor** in the VS Code agent picker and provide a manufacturer
product or category URL. The workspace agent uses the integrated browser to
inspect sources, records canonical metadata and source URLs, runs metadata
validation, and then creates a separate PowerShell generator for supported models.
It stops if the browser or requested page cannot be accessed and reports missing
or uncertain details. The agent requires Node.js and the installed npm
dependencies for metadata validation, plus Windows PowerShell 5.1 for generation.

The agent and extraction skill are instructions, not a hard enforcement mechanism.
Their availability and browser access in a particular VS Code session, as well as
real-product extraction and output fidelity, still need verification on a product
URL. Existing providers do not yet consume canonical metadata.

Source information for existing catalogs may be incomplete or unavailable.
Products, names, and marks belong to their respective owners; this repository is
an independent modeling project.