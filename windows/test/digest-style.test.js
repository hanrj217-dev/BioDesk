'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { codexArgs } = require('../engines');
const { digestPrompt } = require('../digest');
const interests = require('../interests');
const digestStyle = require('../digest-style');

test('style suggestions build on current instructions and stay pending until applied', () => {
  const empty = digestStyle.empty();
  const pending = digestStyle.record(empty, 'Shorter paragraphs', {
    reply: 'I can make the prose more concise.',
    instructions: 'Explain the evidence in short paragraphs.'
  });
  const workflow = 'Use the established evidence structure.';
  const request = digestStyle.conversationPrompt(workflow, pending, 'Use everyday words.');
  assert.match(request, /established evidence structure/);
  assert.match(request, /Shorter paragraphs/);
  assert.match(request, /short paragraphs/);
  assert.match(request, /Use everyday words/);
  assert.equal(pending.applied, '');
  const prompt = style => digestPrompt({
    date: '2026-09-12', timeZone: 'America/Chicago', workflow, ledger: [],
    interests: interests.empty(), language: 'es', style: style.applied
  });
  assert.doesNotMatch(prompt(pending), /Explain the evidence in short paragraphs/);
  const applied = digestStyle.apply(pending);
  assert.match(prompt(applied), /Explain the evidence in short paragraphs/);
  assert.match(prompt(applied), /Set language to es/);
  assert.match(prompt(applied), /complete research HTML/);
  assert.match(prompt(applied), /650 in Experimental Logic and Evidence/);
  assert.equal(applied.pending, null);
  assert.throws(() => digestStyle.record(applied, 'More detail', { reply: ' ', instructions: '' }), /invalid style suggestion/);
});

test('style suggestions request structured output with web search disabled', () => {
  const args = codexArgs({ output: 'style.json', schema: 'style-schema.json', webSearch: false });
  assert.ok(args.includes('web_search="disabled"'));
  assert.ok(!args.includes('--search'));
  assert.ok(args.includes('--output-schema'));
  assert.equal(args[args.indexOf('--sandbox') + 1], 'read-only');
});
