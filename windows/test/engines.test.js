const test=require('node:test'),assert=require('node:assert/strict');
const engines=require('../engines');
test('LM Studio discovers chat models, sends stateless requests and refuses redirects',async()=>{
 const http=require('node:http');
 const calls=[];
 let redirect=false,reply={output:[{type:'reasoning',content:'Hidden'},{type:'message',content:'Connected.'}],stats:{total_output_tokens:7}};
 const server=http.createServer(async(req,res)=>{
  calls.push(req.url);
  if(redirect){res.writeHead(302,{Location:'https://example.org'});res.end();return;}
  res.setHeader('Content-Type','application/json');
  if(req.url==='/api/v1/models'){
   res.end(JSON.stringify({models:[
    {key:'chat',type:'llm',size_bytes:9000,format:'gguf',max_context_length:8192},
    {key:'embed',type:'embedding',size_bytes:7000,format:'gguf'},
    {key:'invalid',type:'llm',size_bytes:0,format:'gguf'}
   ]}));
   return;
  }
  const chunks=[];
  for await(const chunk of req)chunks.push(chunk);
  calls.push(JSON.parse(Buffer.concat(chunks).toString()));
  res.end(JSON.stringify(reply));
 });
 await new Promise((resolve,reject)=>server.listen(0,'127.0.0.1',resolve).once('error',reject));
 try{
  const host='http://127.0.0.1:'+server.address().port;
  const runner=new engines.Runner();
  assert.deepEqual(await runner.models(host),['chat']);
  assert.equal(await runner.lmStudio({host,model:'chat',prompt:'Explain in Spanish, in one short sentence.'}),'Connected.');
  assert.deepEqual(calls.slice(0,3),['/api/v1/models','/api/v1/models','/api/v1/chat']);
  assert.equal(calls[3].store,false);
  assert.deepEqual(calls[3].integrations,[]);
  assert.equal(calls[3].context_length,8192);
  assert.equal(calls[3].input,'Explain in Spanish, in one short sentence.');
  assert.match(calls[3].system_prompt,/Follow the answer language and output format/);
  assert.doesNotMatch(calls[3].system_prompt,/English|Chinese/);
  await assert.rejects(runner.lmStudio({host,model:'embed',prompt:'Hello'}),/unavailable/);
  assert.equal(calls.filter(route=>route==='/api/v1/chat').length,1);
  reply.stats.total_output_tokens=3000;
  await assert.rejects(runner.lmStudio({host,model:'chat',prompt:'Hello'}),/answer limit/);
  redirect=true;
  await assert.rejects(runner.models(host),/redirect/);
 }finally{await new Promise(resolve=>server.close(resolve));}
});
test('daily Codex output requires real recorded web search and completed turn',()=>{const events=[{type:'item.completed',item:{type:'web_search'}},{type:'turn.completed',usage:{input_tokens:20}}].map(JSON.stringify).join('\n');assert.equal(engines.validateEvents(events,true).input_tokens,20);assert.throws(()=>engines.validateEvents(JSON.stringify({type:'turn.completed'}),true),/web search/);assert.throws(()=>engines.validateEvents('',false),/complete/);});
test('process execution supports timeout, input and cancellation without a shell',async()=>{const runner=new engines.Runner();const r=await runner.process(process.execPath,['-e','process.stdin.on("data",x=>process.stdout.write(x))'],{input:'hello',timeout:1000});assert.equal(r.code,0);assert.equal(r.stdout,'hello');await assert.rejects(runner.process(process.execPath,['-e','setTimeout(()=>{},10000)'],{timeout:30}),/timed out/);const pending=runner.process(process.execPath,['-e','setTimeout(()=>{},10000)'],{timeout:5000});runner.cancel();await assert.rejects(pending,/Cancelled/);});
test('Codex discovery only returns native executable and ignores .cmd wrapper',()=>{const fs=require('node:fs'),os=require('node:os'),path=require('node:path');const root=fs.mkdtempSync(path.join(os.tmpdir(),'biodesk-bin-'));fs.writeFileSync(path.join(root,'codex.cmd'),'no');assert.equal(engines.findCodex('',{platform:'win32',paths:[root],home:root}),null);fs.writeFileSync(path.join(root,'codex.exe'),'MZ');assert.equal(engines.findCodex('',{platform:'win32',paths:[root],home:root}),path.join(root,'codex.exe'));assert.throws(()=>engines.findCodex(path.join(root,'codex.cmd'),{platform:'win32',paths:[],home:root}));fs.rmSync(root,{recursive:true});});
test('Codex arguments always isolate run read-only with live search and stdin prompt',()=>{const args=engines.codexArgs({output:'C:\\runs\\answer.txt',schema:'C:\\digest-schema.json',model:'model;not-a-shell'});assert.ok(args.includes('--search'));assert.ok(args.includes('--ignore-user-config'));assert.equal(args[args.indexOf('--sandbox')+1],'read-only');assert.ok(args.includes('--ephemeral'));assert.ok(args.includes('--output-schema'));assert.equal(args.at(-1),'-');assert.equal(args[args.indexOf('--model')+1],'model;not-a-shell');});
