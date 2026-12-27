'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const interests=require('../interests');
const digest=require('../digest');

const scope=interests.validate({fields:['Synthetic biology & bioengineering','Cancer biology'],topics:'CRISPR, cell-free expression\ncrispr'});
test('matching uses both preset fields and specific topic phrases',()=>{
 assert.equal(interests.fieldNames.length,16);
 assert.deepEqual(interests.topics(scope.topics),['CRISPR','cell-free expression']);
 assert.deepEqual(interests.matchingLabels({field:'Synthetic biology',title:'Protein synthesis',methods:'Cell free expression'},scope),
  ['Synthetic biology & bioengineering','cell-free expression']);
 assert.deepEqual(interests.matchingLabels({field:'Sleep neurobiology',title:'Sleep Circuit',sections:[{body:'Darkness.'}]},scope),[]);
 assert.deepEqual(interests.matchingLabels({field:'Development',title:'Brain development',methods:'CRISPR editing'},scope),['CRISPR']);
 assert.throws(()=>interests.validate({fields:['unknown'],topics:''}),/Invalid research interests/);
});

test('fresh search, recovery and repair retain research scope and full-text gates',()=>{
 const base={date:'2026-12-19',timeZone:'America/Chicago',workflow:'Saved workflow.',ledger:[]};
 const prompt=digest.digestPrompt({...base,interests:scope});
 for(const variant of [prompt,digest.recoveryPrompt(prompt,'No sources'),digest.repairPrompt(prompt,{},'Too short')]){
  assert.match(variant,/cell-free expression/);
  assert.match(variant,/original PDF or complete research HTML/);
  assert.match(variant,/14 days, 30 days, then 90 days/);
 }
 assert.doesNotMatch(digest.digestPrompt({...base,interests:interests.empty()}),/<research_interests>/);
});

test('fresh digest depth rejects shallow or reordered sections',()=>{
 const sections=digest.headings.map(heading=>({heading,body:'evidence '.repeat(650)}));
 const issue={papers:[{role:'main',sections}]};
 assert.equal(digest.depthFailure(issue),'');
 sections[6].body='One sentence.';
 assert.match(digest.depthFailure(issue),/Experimental Logic and Evidence/);
 [sections[1],sections[2]]=[sections[2],sections[1]];
 assert.match(digest.depthFailure(issue),/12 required headings/);
});
