const test=require('node:test'),assert=require('node:assert/strict');
const core=require('../core');
test('opening issue persists read state and preserves bookmarks',()=>{assert.deepEqual(core.openIssue({read:[],bookmarked:['x']},'2026-09-12'),{read:['2026-09-12'],bookmarked:['x']});});
test('LM Studio endpoint accepts loopback and optional base path only',()=>{
 assert.equal(core.localEndpoint('http://localhost:1234/v1','/api/v1/models'),'http://localhost:1234/api/v1/models');
 assert.equal(core.localEndpoint('http://[::1]:1234','/api/v1/chat'),'http://[::1]:1234/api/v1/chat');
 for(const s of ['https://evil.test','http://localhost@evil.test','http://localhost:1234/x','http://localhost:1234/?token=x','http://127.1:1234','http://user@localhost'])assert.throws(()=>core.localEndpoint(s,'/api/v1/models'),/local LM Studio address/);
});
test('legacy Ollama selection migrates without carrying its endpoint or model',()=>{
 const legacy={followUp:'ollama',ollamaHost:'http://127.0.0.1:11434',ollamaModel:'former',automatic:true,codexPath:'C:/codex.exe'};
 assert.deepEqual(core.migrateSettings(legacy),{followUp:'lmStudio',automatic:true,codexPath:'C:/codex.exe'});
 assert.deepEqual(core.migrateSettings({followUp:'codex'}),{followUp:'codex'});
});
const paper=(n,role='notable')=>({role,title:'Paper '+n,doi:'10.1/'+n,url:'https://example.org/'+n,journal:'Journal',publicationDate:'2026-09-12',authors:'A',affiliations:'Lab',field:'Bio',system:'Cells',methods:'Methods',sections:Array.from({length:role==='main'?13:1},(_,i)=>({heading:'Heading '+i,body:'Evidence.'}))});
const issue=()=>({schemaVersion:1,date:'2026-09-12',title:'Daily',overview:'Overview',selectionNote:'Coverage',papers:[paper(1,'main'),paper(2),paper(3),paper(4)]});
test('a focused digest can contain fewer notable papers with a coverage note',()=>{
 const focused=issue();focused.papers=focused.papers.slice(0,2);
 assert.equal(core.validateDigest(focused,focused.date),focused);
 assert.throws(()=>core.validateDigest({...focused,selectionNote:''},focused.date),/coverage note/);
});
test('JSON import stores its origin without changing the source object',()=>{
 const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'biodesk-import-'));
 try {
  const library=new core.Library(root),original=issue();
  library.importDigest(original);
  assert.equal(new core.Library(root).load()[0].imported,true);
  assert.equal(original.imported,undefined);
  assert.throws(()=>library.importDigest(original),/already exists/);
 }finally{fs.rmSync(root,{recursive:true,force:true});}
});
test('schedule catches up only current local day after 9am and never repeats attempted day',()=>{const now=new Date(2026,8,12,9,1);assert.equal(core.dueDay(now,[],null),'2026-09-12');assert.equal(core.dueDay(new Date(2026,8,12,8,59),[],null),null);assert.equal(core.dueDay(now,[],'2026-09-12'),null);assert.equal(core.dueDay(now,['2026-09-12'],null),null);});
test('library atomically saves unique issues, automatic read and per-paper chats, preserves corrupt files',()=>{const fs=require('node:fs'),os=require('node:os'),path=require('node:path');const root=fs.mkdtempSync(path.join(os.tmpdir(),'biodesk-test-'));const lib=new core.Library(root);lib.add(issue());assert.throws(()=>lib.add(issue()),/already exists/);lib.markRead(issue().date,true);assert.deepEqual(new core.Library(root).reader.read,[issue().date]);lib.chat(core.paperID(paper(1)),[{role:'user',text:'Why?'}]);assert.equal(lib.chat(core.paperID(paper(1)))[0].text,'Why?');fs.writeFileSync(path.join(root,'issues','broken.json'),'{');assert.throws(()=>lib.load(),/preserved/);assert.equal(fs.readFileSync(path.join(root,'issues','broken.json'),'utf8'),'{');fs.rmSync(root,{recursive:true});});
test('bundled Codex resources are materialized outside app.asar for external executables',()=>{const fs=require('node:fs'),os=require('node:os'),path=require('node:path');const root=fs.mkdtempSync(path.join(os.tmpdir(),'biodesk-resource-'));const target=core.materializeResource(root,'digest-schema.json','{"schemaVersion":1}');assert.equal(target,path.join(root,'resources','digest-schema.json'));assert.equal(fs.readFileSync(target,'utf8'),'{"schemaVersion":1}');assert.throws(()=>core.materializeResource(root,'../bad.json','x'),/Invalid resource/);fs.rmSync(root,{recursive:true});});
test('new digest requires exact date, 1+3 papers, detailed main, unique uncovered identities',()=>{const d=issue();assert.equal(core.validateDigest(d,'2026-09-12',new Set()),d);assert.throws(()=>core.validateDigest(d,'2026-09-13',new Set()));assert.throws(()=>core.validateDigest({...d,papers:d.papers.slice(1)},d.date,new Set()));assert.throws(()=>core.validateDigest({...d,papers:[d.papers[0],d.papers[1],d.papers[1],d.papers[3]]},d.date,new Set()));assert.throws(()=>core.validateDigest(d,d.date,new Set([core.paperID(d.papers[0])])));assert.throws(()=>core.validateDigest({...d,papers:[{...d.papers[0],sections:[]},...d.papers.slice(1)]},d.date,new Set()));assert.equal(core.paperID({...paper(1),doi:' HTTPS://doi.org/10.1/1 '}),core.paperID(paper(1)));});
