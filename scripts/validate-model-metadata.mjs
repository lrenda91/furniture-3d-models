import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import Ajv from 'ajv';
import addFormats from 'ajv-formats';

const repositoryRoot = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const schemaPath = path.join(repositoryRoot, '_shared', 'model.schema.json');
const schema = JSON.parse(fs.readFileSync(schemaPath, 'utf8'));
const ajv = new Ajv({ allErrors: true, strict: true });
addFormats(ajv);
const validate = ajv.compile(schema);
const metadataPaths = process.argv.slice(2);

if (metadataPaths.length === 0) {
  console.error('Usage: npm run validate:metadata -- <metadata.json> [more metadata.json files]');
  process.exit(2);
}

function referencedAssets(metadata) {
  const assets = [];

  for (const [index, material] of (metadata.materials ?? []).entries()) {
    if (material.texture?.kind === 'asset') {
      assets.push({ pointer: `/materials/${index}/texture/assetPath`, assetPath: material.texture.assetPath });
    }
  }

  for (const [variantIndex, variant] of (metadata.variants ?? []).entries()) {
    if (variant.geometry?.kind !== 'components') continue;
    for (const [componentIndex, component] of variant.geometry.components.entries()) {
      if (component.shape?.kind === 'mesh') {
        assets.push({
          pointer: `/variants/${variantIndex}/geometry/components/${componentIndex}/shape/assetPath`,
          assetPath: component.shape.assetPath
        });
      }
    }
  }

  return assets;
}

let failed = false;

for (const inputPath of metadataPaths) {
  const metadataPath = path.resolve(inputPath);
  let metadata;
  let inputFailed = false;

  try {
    metadata = JSON.parse(fs.readFileSync(metadataPath, 'utf8'));
  } catch (error) {
    console.error(`${inputPath}: ${error.message}`);
    failed = true;
    inputFailed = true;
    continue;
  }

  if (!validate(metadata)) {
    for (const error of validate.errors ?? []) {
      console.error(`${inputPath}${error.instancePath || '/'}: ${error.message}`);
    }
    failed = true;
    inputFailed = true;
    continue;
  }

  const metadataDirectory = path.dirname(metadataPath);
  for (const asset of referencedAssets(metadata)) {
    const assetPath = path.resolve(metadataDirectory, asset.assetPath);
    const relativePath = path.relative(metadataDirectory, assetPath);
    if (relativePath.startsWith(`..${path.sep}`) || relativePath === '..' || path.isAbsolute(relativePath)) {
      console.error(`${inputPath}${asset.pointer}: asset path escapes the metadata directory`);
      failed = true;
      inputFailed = true;
    } else if (!fs.existsSync(assetPath) || !fs.statSync(assetPath).isFile()) {
      console.error(`${inputPath}${asset.pointer}: referenced asset not found: ${asset.assetPath}`);
      failed = true;
      inputFailed = true;
    }
  }

  if (!inputFailed) console.log(`${inputPath}: valid`);
}

process.exit(failed ? 1 : 0);