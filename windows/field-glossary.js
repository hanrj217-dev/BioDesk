'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { fieldsForTag, normalize } = require('./interests');
const { language } = require('./reading');

// Both apps use the same catalog. The Windows packager stages it in resources.
const packaged = path.join(__dirname, 'resources', 'field-glossary.json');
const catalogPath = fs.existsSync(packaged) ? packaged : path.join(
  __dirname, '..', 'macos', 'Sources', 'BioDesk', 'Resources', 'field-glossary.json'
);
const catalog = JSON.parse(fs.readFileSync(catalogPath, 'utf8'));

function definitions(field) {
  return fieldsForTag(field).flatMap(name => catalog[name] ?? []);
}

function keys(definition) {
  return [...definition.aliases, ...Object.values(definition.terms).map(entry => entry.term)].map(normalize);
}

function entries(field, lang, excluding = []) {
  const seen = new Set(excluding.map(entry => normalize(entry.term)));
  const localized = [];
  for (const definition of definitions(field)) {
    const entry = definition.terms[language(lang)];
    const aliases = keys(definition);
    if (!entry || aliases.some(alias => seen.has(alias))) continue;
    for (const alias of aliases) seen.add(alias);
    localized.push(entry);
  }
  return localized;
}

function definitionFor(selection, field, lang) {
  const key = normalize(selection);
  if (!key) return undefined;
  return definitions(field).find(definition => keys(definition).includes(key))?.terms[language(lang)];
}

module.exports = { entries, definitionFor };
