'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { entries, definitionFor } = require('../field-glossary');
const { fieldNames } = require('../interests');
const { languages } = require('../reading');

test('the shared field glossary is available in every field and digest language', () => {
  for (const field of fieldNames) {
    for (const lang of Object.keys(languages)) {
      const glossary = entries(field, lang);
      assert.ok(glossary.length >= 2, `${field} (${lang})`);
      assert.ok(glossary.every(entry => entry.term.trim() && entry.explanation.trim()));
    }
  }
  assert.deepEqual(entries('Unclassified', 'en'), []);
});

test('field and jargon aliases select localized entries without duplicating paper definitions', () => {
  const field = 'Synthetic biology';
  const definition = definitionFor('(CFPS)', field, 'es');
  assert.equal(definition.term, 'Síntesis de proteínas libre de células');
  assert.deepEqual(definitionFor('sintesis de proteinas libre de celulas', field, 'es'), definition);
  assert.equal(definitionFor('CFPS', 'Plant biology', 'es'), undefined);
  const glossary = entries(field, 'es', [{ term: 'CFPS', explanation: 'Paper-specific explanation.' }]);
  assert.ok(!glossary.some(entry => entry.term === definition.term));
});
