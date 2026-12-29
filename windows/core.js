'use strict';
const crypto=require('node:crypto');
const fs=require('node:fs'),path=require('node:path');
const reading=require('./reading');
const hash=s=>crypto.createHash('sha256').update(s).digest('hex');
const paperID=p=>hash(p.doi?p.doi.toLowerCase().trim().replaceAll('https://doi.org/','').replaceAll('http://doi.org/','').replaceAll('doi:','').trim():p.url+p.title);
function safeURL(s){try{const u=new URL(s);return ['http:','https:'].includes(u.protocol)&&!!u.hostname&&!u.username&&!u.password?u.href:null;}catch{return null;}}
function validDay(s){
 if(typeof s!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(s))return false;
 const date=new Date(s+'T12:00:00Z');
 return Number.isFinite(date.getTime())&&date.toISOString().slice(0,10)===s;
}
function validateDigest(d,expected,covered=new Set()){
 if(!d||d.schemaVersion!==1||!validDay(d.date)||d.date!==expected||typeof d.title!=='string'||!d.title.trim()||!Array.isArray(d.papers)||d.papers.length>4||d.papers.filter(p=>p?.role==='main').length!==1)throw Error('Digest must have today’s date, one main paper and up to three notable papers.');
 if(d.papers.length<4&&(typeof d.selectionNote!=='string'||!d.selectionNote.trim()))throw Error('A digest with fewer than three notable papers needs a coverage note.');
 if(d.language!==undefined&&!Object.hasOwn(reading.languages,d.language))throw Error('Unsupported summary language.');
 const seen=new Set();for(const p of d.papers){
  if(!p||!['main','notable'].includes(p.role)||!safeURL(p.url)||!['title','doi','journal','publicationDate','authors','affiliations','field','system','methods'].every(k=>typeof p[k]==='string')||!p.title.trim()||!Array.isArray(p.sections)||p.sections.length<(p.role==='main'?(d.language?12:13):1)||!p.sections.every(s=>typeof s?.heading==='string'&&s.heading.trim()&&typeof s.body==='string'&&s.body.trim()))throw Error('A paper lacks verified source information or required reading sections.');
  if(p.jargon!==undefined&&(!Array.isArray(p.jargon)||p.jargon.some(j=>!reading.term(j?.term)||typeof j.explanation!=='string'||!j.explanation.trim())))throw Error('Invalid jargon glossary.');
  const id=paperID(p);if(seen.has(id)||covered.has(id))throw Error('A previously covered or duplicate paper was rejected.');seen.add(id);
 }return d;
}
function openIssue(state,date){return {...state,read:[...new Set([...state.read,date])]};}
function dayKey(now=new Date()){return `${now.getFullYear()}-${String(now.getMonth()+1).padStart(2,'0')}-${String(now.getDate()).padStart(2,'0')}`;}
function dueDay(now,existing,attempt){const day=dayKey(now);return now.getHours()>=9&&!existing.includes(day)&&attempt!==day?day:null;}
function localEndpoint(host,route){
 const message='Use a local LM Studio address such as http://127.0.0.1:1234.';
 const address=typeof host==='string'?host.trim():'';
 const raw=address.match(/^https?:\/\/(\[[^\]]+\]|[^:/?#]+)/i)?.[1]?.toLowerCase();
 let url;
 try{url=new URL(address);}catch{throw Error(message);}
 if(!['http:','https:'].includes(url.protocol)||!['localhost','127.0.0.1','[::1]'].includes(raw)||
    url.hostname!==raw||url.username||url.password||address.includes('?')||address.includes('#')||
    !['/','/v1','/v1/','/api/v1','/api/v1/'].includes(url.pathname))throw Error(message);
 url.pathname=route;
 return url.href;
}
function migrateSettings(saved){
 const {ollamaHost,ollamaModel,...current}=saved;
 if(current.followUp==='ollama')current.followUp='lmStudio';
 return current;
}
function atomic(file,value){const tmp=file+'.'+crypto.randomUUID()+'.tmp';fs.writeFileSync(tmp,JSON.stringify(value,null,2),{flag:'wx',mode:0o600});try{fs.renameSync(tmp,file);}catch(e){fs.unlinkSync(tmp);throw e;}}
function readJSON(file,fallback){if(!fs.existsSync(file))return fallback;try{return JSON.parse(fs.readFileSync(file,'utf8'));}catch{throw Error('Could not read '+path.basename(file)+'. Your original files have been preserved.');}}
function materializeResource(root,name,content){
 if(!/^[A-Za-z0-9._-]+$/.test(name))throw Error('Invalid resource name.');
 const target=path.join(root,'resources',name);fs.mkdirSync(path.dirname(target),{recursive:true});
 const data=Buffer.isBuffer(content)?content:Buffer.from(String(content));
 if(!fs.existsSync(target)||!fs.readFileSync(target).equals(data))fs.writeFileSync(target,data,{mode:0o600});
 return target;
}
class Library{
 constructor(root){this.root=root;for(const d of ['', 'issues','conversations','runs'])fs.mkdirSync(path.join(root,d),{recursive:true});this.reader=readJSON(path.join(root,'reader-state.json'),{read:[],bookmarked:[]});this.reader.jargon=this.reader.jargon||{};if(!Array.isArray(this.reader.read)||!Array.isArray(this.reader.bookmarked))throw Error('Invalid reader-state.json; original preserved.');}
 load(){return fs.readdirSync(path.join(this.root,'issues')).filter(f=>f.endsWith('.json')).map(f=>{const d=readJSON(path.join(this.root,'issues',f));if(!d||!validDay(d.date)||!Array.isArray(d.papers))throw Error('Could not read '+f+'. Your original files have been preserved.');return d;}).sort((a,b)=>b.date.localeCompare(a.date));}
 add(d){if(!validDay(d.date))throw Error('Invalid issue date.');const file=path.join(this.root,'issues',d.date+'.json');if(fs.existsSync(file))throw Error('An issue for this date already exists; it was not overwritten.');validateDigest(d,d.date,new Set(this.load().flatMap(d=>d.papers.map(paperID))));const tmp=file+'.'+crypto.randomUUID()+'.tmp';fs.writeFileSync(tmp,JSON.stringify(d,null,2),{flag:'wx',mode:0o600});try{fs.linkSync(tmp,file);}finally{fs.unlinkSync(tmp);}}
 importDigest(d){const imported={...d,imported:true};this.add(imported);return imported;}
 markRead(date,on){if(!validDay(date))throw Error('Invalid issue date.');this.reader.read=on?[...new Set([...this.reader.read,date])]:this.reader.read.filter(x=>x!==date);atomic(path.join(this.root,'reader-state.json'),this.reader);return this.reader;}
 bookmark(date,on){if(!validDay(date))throw Error('Invalid issue date.');this.reader.bookmarked=on?[...new Set([...this.reader.bookmarked,date])]:this.reader.bookmarked.filter(x=>x!==date);atomic(path.join(this.root,'reader-state.json'),this.reader);return this.reader;}
 saveJargon(id,entry){if(!/^[a-f0-9]{64}$/.test(id))throw Error('Invalid paper.');const valid=reading.mergeJargon([], [entry]);if(!valid.length)throw Error('Invalid jargon explanation.');const next={...this.reader,jargon:{...this.reader.jargon,[id]:reading.mergeJargon(this.reader.jargon[id]||[],valid)}};atomic(path.join(this.root,'reader-state.json'),next);this.reader=next;return next.jargon[id];}
 chat(id,messages){if(!/^[a-f0-9]{64}$/.test(id))throw Error('Invalid paper.');const file=path.join(this.root,'conversations',hash(id)+'.json');if(messages!==undefined){atomic(file,messages);return messages;}const result=readJSON(file,[]);if(!Array.isArray(result))throw Error('Invalid discussion file; original preserved.');return result;}
}
module.exports={openIssue,localEndpoint,migrateSettings,hash,paperID,safeURL,validDay,validateDigest,Library,atomic,readJSON,materializeResource,dayKey,dueDay};
