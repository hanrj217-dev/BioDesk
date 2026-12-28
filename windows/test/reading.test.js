'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const reading=require('../reading'),digest=require('../digest'),{Library,paperID}=require('../core'),interests=require('../interests');
test('all three summary languages propagate through generation and recovery',()=>{
 for(const language of Object.keys(reading.languages)){
  const prompt=digest.digestPrompt({date:'2026-12-27',timeZone:'America/Chicago',workflow:'Legacy English only',ledger:[],interests:interests.empty(),language});
  assert.ok(prompt.includes(reading.languages[language]));assert.ok(prompt.includes('Set language to '+language));
  assert.ok(digest.recoveryPrompt(prompt,'none').includes('Set language to '+language));
 }
 assert.equal(reading.headingLabel('2. Background','zh-Hans'),'1. 背景');
 assert.equal(reading.headingLabel('12. Research Takeaway','es'),'12. Conclusión para la investigación');
 assert.ok(reading.isPaperInformation('1. Paper Information'));
});
test('Chinese text passes equivalent depth without whitespace and needs glossary',()=>{
 const jargon=Array.from({length:5},(_,i)=>({term:'Term '+i,explanation:'解释'}));
 const sections=digest.headings.map(heading=>({heading,body:'基因表达调控'.repeat(250)}));
 const issue={language:'zh-Hans',papers:[{role:'main',sections,jargon}]};
 assert.equal(digest.depthFailure(issue,'zh-Hans'),'');
 assert.match(digest.depthFailure(issue,'es'),/language/);
 assert.match(digest.depthFailure({...issue,papers:[{...issue.papers[0],jargon:[]}]},'zh-Hans'),/jargon/);
});
test('normalizes matching unnumbered headings before validation and preserves the evidence checks',()=>{
 const jargon=Array.from({length:5},(_,i)=>({term:'Term '+i,explanation:'Plain explanation'}));
 const sections=digest.headings.map(heading=>({heading:heading.replace(/^\d+\. /,''),body:'verified '.repeat(660)}));
 const issue={language:'en',papers:[{role:'main',sections,jargon}]};
 const normalized=digest.restoreHeadingNumbers(issue);
 assert.equal(digest.depthFailure(normalized,'en'),'');
 assert.deepEqual(normalized.papers[0].sections.map(s=>s.heading),digest.headings);
 assert.deepEqual(normalized.papers[0].sections.map(s=>s.body),sections.map(s=>s.body));
 assert.equal(sections[0].heading,'Background');
 sections[6].body='Too short.';
 assert.match(digest.depthFailure(digest.restoreHeadingNumbers(issue),'en'),/Experimental Logic and Evidence/);
 sections[0].heading='2. Background';
 assert.match(digest.depthFailure(digest.restoreHeadingNumbers(issue),'en'),/12 required headings/);
 sections[0].heading='Background';
 [sections[0],sections[1]]=[sections[1],sections[0]];
 assert.match(digest.depthFailure(digest.restoreHeadingNumbers(issue),'en'),/12 required headings/);
});
test('selected jargon persists in per-paper archive state, canonicalizes and deduplicates',()=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'biodesk-jargon-'));
 try{
  const library=new Library(root),id=paperID({doi:'10.1/test'});
  library.saveJargon(id,{term:'  DNA  methylation ',explanation:'A chemical mark on DNA.'});
  library.saveJargon(id,{term:'dna methylation',explanation:'A newer definition.'});
  const saved=new Library(root).reader.jargon[id];
  assert.equal(saved.length,1);assert.equal(saved[0].explanation,'A newer definition.');
  assert.equal(reading.mergeJargon([{term:'DNA methylation',explanation:'Original'}],saved).length,1);
  assert.equal(reading.term('a'.repeat(161)),'');
  assert.match(reading.jargonPrompt({title:'P',sections:[],url:'https://example.org'},'DNA','es',true),/Spanish.*one or two short/);
 }finally{fs.rmSync(root,{recursive:true,force:true});}
});
