'use strict';
const interests=window.bioDeskInterests,reading=window.bioDeskReading;
let jargonSelection=null;
let styleConversation=null,styleRequest=false;
const $=id=>document.getElementById(id);
let state=null,selectedDate=null,selectedPaper=null,filter='all',search='',messages=[],chatPaper=null,chatRequest=0,searchFrame=0,lastNotice='';
function el(tag,cls='',text=''){const n=document.createElement(tag);if(cls)n.className=cls;if(text)n.textContent=text;return n;}
function clear(node){node.replaceChildren();}
function safeLink(url){try{const u=new URL(url);return ['http:','https:'].includes(u.protocol)&&u.hostname&&!u.username&&!u.password?u.href:null;}catch{return null;}}
function notify(message){if(!message)return;const n=$('banner');n.textContent=message;n.hidden=false;clearTimeout(notify.timer);notify.timer=setTimeout(()=>n.hidden=true,6500);}
async function call(name,...args){try{return await window.biodesk[name](...args);}catch(e){if(e.report){state={...state,error:e.report};renderError();notify(e.report.summary||e.report.message);}else notify(e.message||String(e));throw e;}}
function inline(parent,text){const re=/\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)|\*\*([^*]+)\*\*/g;let last=0,m;while((m=re.exec(text))){if(m.index>last)parent.append(document.createTextNode(text.slice(last,m.index)));if(m[3])parent.append(el('strong','',m[3]));else{const safe=safeLink(m[2]);if(safe){const a=el('a','',m[1]);a.href=safe;a.addEventListener('click',e=>{e.preventDefault();call('openLink',safe).catch(()=>{});});parent.append(a);}else parent.append(document.createTextNode(m[0]));}last=re.lastIndex;}if(last<text.length)parent.append(document.createTextNode(text.slice(last)));}
function markdown(parent,text){const lines=String(text||'').split(/\r?\n/);let para=[],list=null;const flush=()=>{if(para.length){const p=el('p');inline(p,para.join(' '));parent.append(p);para=[];}list=null;};for(const line of lines){const s=line.trim();if(!s){flush();continue;}const heading=s.match(/^(#{1,4})\s+(.+)$/);if(heading){flush();const h=el('h'+Math.min(4,heading[1].length+1));inline(h,heading[2]);parent.append(h);continue;}if(/^[-*_]{3,}$/.test(s)){flush();parent.append(el('hr'));continue;}const bullet=s.match(/^[-*+]\s+(.+)$/);if(bullet){if(para.length)flush();if(!list){list=el('ul');parent.append(list);}const li=el('li');inline(li,bullet[1]);list.append(li);continue;}const numbered=s.match(/^\d+[.)]\s+(.+)$/);if(numbered){if(para.length)flush();if(!list){list=el('ol');parent.append(list);}const li=el('li');inline(li,numbered[1]);list.append(li);continue;}if(s.startsWith('>')){flush();const q=el('blockquote');inline(q,s.slice(1).trim());parent.append(q);continue;}if(/^\*\*[^*]+\*\*$/.test(s)){flush();const h=el('h4','',s.slice(2,-2));parent.append(h);continue;}para.push(s);}flush();}
function issue(){return state?.issues.find(d=>d.date===selectedDate)||null;}
function renderList(){
 const root=$('issueList'),fragment=document.createDocumentFragment();
 const scope=state.settings.researchInterests;
 const active=interests.active(scope);
 const onlyMatching=active&&$('interestFilter').checked;
 $('interestFilter').disabled=!active;
 if(!active)$('interestFilter').checked=false;
 $('interestsSummary').textContent=active?[...scope.fields,...interests.topics(scope.topics)].join(' · '):'All biology';
 let count=0;
 for(const d of state.issues){
  const read=state.reader.read.includes(d.date),saved=state.reader.bookmarked.includes(d.date);
  if((filter==='unread'&&read)||(filter==='saved'&&!saved)||(filter==='imported'&&!d.imported&&d.importedMarkdown==null))continue;
  const text=[d.title,d.date,...d.papers.flatMap(p=>[p.title,p.field])].join(' ').toLowerCase();
  if(!text.includes(search))continue;
  const matches=onlyMatching?d.papers.filter(p=>interests.matchingLabels(p,scope).length).length:0;
  if(onlyMatching&&!matches)continue;
  count++;
  const row=el('button','issue-row'+(d.date===selectedDate?' selected':'')+(read?'':' unread'));
  const paperCount=onlyMatching?`${matches} matching ${matches===1?'paper':'papers'}`:`${d.papers.length} papers`;
  row.append(el('span','date',d.date),el('span','title',d.title),el('span','meta',`${paperCount} · ${saved?'★ Saved':read?'Read':'Unread'}`));
  row.onclick=()=>openIssue(d.date).catch(()=>{});
  fragment.append(row);
 }
 if(!count&&state.issues.length)fragment.append(el('p','empty-list','No matching issues'));
 root.replaceChildren(fragment);
 $('count').textContent=`${count} ${count===1?'issue':'issues'}`;
}
function glossaryList(entries){
 const list=el('dl');
 for(const entry of entries)list.append(el('dt','',entry.term),el('dd','',entry.explanation));
 return list;
}
function renderReader(){
 const d=issue();
 $('readerTitle').textContent=d?.title||'Your reading library';
 $('readerDate').textContent=d?.date||'';
 $('readButton').hidden=!d;$('bookmarkButton').hidden=!d;$('exportButton').hidden=!d;
 if(!d)return;
 $('readButton').textContent=state.reader.read.includes(d.date)?'Mark unread':'Mark read';
 $('bookmarkButton').textContent=state.reader.bookmarked.includes(d.date)?'★ Saved':'☆ Save';
 const body=$('readerBody');body.className='article';clear(body);
 const overview=el('div','overview');markdown(overview,d.story||d.overview);body.append(overview);
 for(const p of d.papers){
  const paper=el('section','paper');paper.dataset.paperId=paperID(p);
  paper.append(el('span','eyebrow',p.role==='main'?'MAIN PAPER':'WORTH A LOOK'),el('h2','',p.title));
  paper.append(el('p','paper-meta',[p.journal,p.publicationDate].filter(Boolean).join(' · ')));
  if(p.field)paper.append(el('p','paper-field',p.field));
  const matches=interests.matchingLabels(p,state.settings.researchInterests);
  if(matches.length)paper.append(el('p','paper-field','Matches your interests: '+matches.join(' · ')));
  const href=safeLink(p.url);
  if(href){
   const a=el('a','','Original paper');
   a.href=href;
   a.onclick=e=>{e.preventDefault();call('openLink',href).catch(()=>{});};
   paper.append(a);
  }
  const glossary=reading.mergeJargon(p.jargon,state.reader.jargon?.[paperID(p)]||[]);
  const language=reading.language(d.language);
  let hasGlossary=false;
  const addGlossary=()=>{
   if(hasGlossary)return;
   hasGlossary=true;
   if(glossary.length){
    const block=el('section','glossary');
    block.append(el('h3','',{'zh-Hans':'术语速查',es:'Glosario',en:'Jargon glossary'}[language]),glossaryList(glossary));
    paper.append(block);
   }
   if(p._fieldGlossary.length){
    const block=el('details','glossary');
    block.append(el('summary','',{'zh-Hans':'领域术语',es:'Glosario del campo',en:'Field glossary'}[language]),glossaryList(p._fieldGlossary));
    paper.append(block);
   }
  };
  for(const section of p.sections){
   if(reading.isPaperInformation(section.heading))continue;
   const block=el('section','section');
   block.append(el('h3','',reading.headingLabel(section.heading,d.language)));markdown(block,section.body);paper.append(block);
   if(/Background$/i.test(section.heading))addGlossary();
  }
  if(!hasGlossary)addGlossary();
  body.append(paper);
  if(p.role==='main'){
   const details=el('details','selection-note'),note=el('div');
   details.append(el('summary','','About this issue & source coverage'));
   for(const source of d.papers){
    note.append(el('h4','',source.title));
    const relevant=[source.journal,source.publicationDate,source.doi?'DOI: '+source.doi:'',source.authors,source.affiliations,source.system,source.methods].filter(Boolean);note.append(el('p','paper-meta',relevant.join(' · ')));
   }
   if(d.selectionNote)markdown(note,d.selectionNote);
   details.append(note);body.append(details);
  }
 }
}
async function loadChat(){const paper=selectedPaper,request=++chatRequest;if(!paper){chatPaper=null;messages=[];renderChat();return;}try{const next=await call('chat',paper);if(request!==chatRequest||paper!==selectedPaper)return;chatPaper=paper;messages=next;}catch{if(request!==chatRequest||paper!==selectedPaper)return;chatPaper=paper;messages=[];}renderChat();}
function renderChat(){const root=$('chatList'),follow=root.scrollHeight-root.scrollTop-root.clientHeight<36,fragment=document.createDocumentFragment();clear(root);if(!selectedPaper){root.append(el('p','muted','Choose a paper to ask a follow-up question.'));return;}if(!messages.length)fragment.append(el('p','muted','Ask about methods, evidence, or what remains uncertain.'));for(const m of messages){const x=el('div','message '+(m.role==='assistant'?'assistant':'user'));x.append(el('div','who',m.role==='assistant'?(m.provider||'Paperase'):'You'));const bubble=el('div','bubble');markdown(bubble,m.text);x.append(bubble);fragment.append(x);}root.append(fragment);if(follow)root.scrollTop=root.scrollHeight;}
function renderDiscussion({reloadChat=true}={}){const d=issue(),select=$('paperSelect'),fragment=document.createDocumentFragment();clear(select);for(const p of d?.papers||[]){const id=paperID(p),option=el('option','',p.title);option.value=id;fragment.append(option);}select.append(fragment);const available=[...select.options].map(x=>x.value);if(!available.includes(selectedPaper))selectedPaper=available[0]||null;select.value=selectedPaper||'';select.disabled=!selectedPaper;$('engineSelect').value=state.settings.followUp;$('engineHint').textContent=state.settings.followUp==='lmStudio'?(state.settings.lmStudioModel||'Choose an LM Studio model in Settings.'):'Codex can verify sources online.';syncControls();if(reloadChat&&chatPaper!==selectedPaper)loadChat();}
function paperID(p){const text=p.doi?p.doi.toLowerCase().trim().replaceAll('https://doi.org/','').replaceAll('http://doi.org/','').replaceAll('doi:','').trim():p.url+p.title;/* Backend ID is SHA256; use the stable ID provided by main below. */return p._id||text;}
function syncControls(){const d=issue();$('explainJargon').disabled=state.busy;const noModel=state.settings.followUp==='lmStudio'&&!state.settings.lmStudioModel;$('generateButton').disabled=state.busy||state.issues.some(x=>x.date===state.today);$('cancelButton').hidden=!state.busy;$('sendButton').disabled=state.busy||!selectedPaper||noModel;$('question').disabled=state.busy||!selectedPaper;syncStyleControls();if(d){$('readButton').textContent=state.reader.read.includes(d.date)?'Mark unread':'Mark read';$('bookmarkButton').textContent=state.reader.bookmarked.includes(d.date)?'★ Saved':'☆ Save';}}
function issueKey(s){return s.issues.map(d=>`${d.date}:${d.title}:${d.papers.length}`).join('|');}
function interestKey(s){return JSON.stringify(s.settings.researchInterests);}
function listKey(s){return `${issueKey(s)}|${s.reader.read.join(',')}|${s.reader.bookmarked.join(',')}|${interestKey(s)}`;}
function readerKey(s){return `${selectedDate}|${s.reader.read.includes(selectedDate)}|${s.reader.bookmarked.includes(selectedDate)}|${interestKey(s)}|${JSON.stringify(s.reader.jargon||{})}`;}
function discussionKey(s){return `${selectedDate}|${selectedPaper}|${s.settings.followUp}|${s.settings.lmStudioModel}`;}
function showStatus(){const message=(state.error&&(state.error.summary||state.error.message))||(state.busy&&state.status);if(message&&message!==lastNotice){lastNotice=message;notify(message);}if(!message)lastNotice='';}
function renderError(){
 const report=state?.error,panel=$('errorPanel');
 if(!panel||!report){if(panel)panel.hidden=true;return;}
 $('errorCode').textContent=report.code||'BD-UNK-000';$('errorTitle').textContent=report.title||'Paperase problem';$('errorMessage').textContent=report.message||'Unexpected Paperase problem.';
 const steps=$('errorSteps');clear(steps);for(const step of report.workflow||[]){steps.append(el('li','',step));}
 panel.hidden=false;
}
function render(){if(!state)return;renderList();renderReader();renderDiscussion();syncControls();showStatus();}
function renderStateChange(previous,next){const oldList=listKey(previous),oldReader=readerKey(previous),oldDiscussion=discussionKey(previous);if(oldList!==listKey(next))renderList();if(oldReader!==readerKey(next))renderReader();if(oldDiscussion!==discussionKey(next))renderDiscussion();syncControls();showStatus();renderError();}
async function openIssue(date){selectedDate=date;selectedPaper=null;state=await call('openIssue',date);render();$('readerScroll').scrollTop=0;}
function showInterests(){
 const scope=state.settings.researchInterests,container=$('researchFields');
 clear(container);
 for(const field of interests.fieldNames){
  const label=el('label','interest-check'),input=el('input');
  input.type='checkbox';input.value=field;input.checked=scope.fields.includes(field);
  label.append(input,document.createTextNode(field));container.append(label);
 }
 $('researchTopics').value=scope.topics;
 $('interestsDialog').showModal();
}
function showSettings(){
 const s=state.settings;
 $('automatic').checked=s.automatic;
 $('summaryLanguage').value=s.summaryLanguage||'en';
 $('settingEngine').value=s.followUp;
 $('lmStudioHost').value=s.lmStudioHost;
 setModels([],s.lmStudioModel);
 $('codexModel').value=s.codexModel;
 $('codexPath').textContent=s.codexPath||'Auto-discover Codex';
 $('codexStatus').textContent=s.connected?'Connected to Codex':s.codexAvailable?'Codex found · check login':'Codex executable not found';
 refreshEngineControls();
 $('settingsDialog').showModal();
 if(s.followUp==='lmStudio')refreshModels().catch(()=>{});
}
function setArchiveFilter(next){
 filter=next;
 for(const button of document.querySelectorAll('.filters button')){
  const selected=button.dataset.filter===next;
  button.classList.toggle('selected',selected);
  button.setAttribute('aria-pressed',String(selected));
 }
 renderList();
}

function syncStyleControls(){
 const unavailable=!styleConversation||styleRequest||state.busy;
 $('styleAdvice').disabled=styleRequest;
 $('sendStyle').disabled=unavailable||!$('styleAdvice').value.trim();
 $('applyStyle').disabled=unavailable||!styleConversation?.pending;
 $('resetStyle').disabled=unavailable||!(styleConversation?.applied||styleConversation?.pending||styleConversation?.turns.length);
 $('cancelStyle').hidden=!styleRequest;
}

function renderStyleConversation(){
 const style=styleConversation;
 if(!style)return;
 const conversation=$('styleTurns');
 clear(conversation);
 if(!style.turns.length)conversation.append(el('p','muted','Style suggestions will appear here.'));
 for(const turn of style.turns){
  for(const [sender,text,kind] of [['You',turn.advice,'user'],['Codex',turn.reply,'assistant']]){
   const message=el('div','message '+kind);
   message.append(el('div','who',sender),el('div','bubble',text));
   conversation.append(message);
  }
 }
 $('activeStyle').hidden=!style.applied;
 $('activeStyleText').textContent=style.applied;
 $('styleProposal').hidden=!style.pending;
 $('styleProposalText').textContent=style.pending||'';
 const scroll=conversation.parentElement;
 scroll.scrollTop=scroll.scrollHeight;
 syncStyleControls();
}

async function showStyle(){
 $('styleStatus').textContent='';
 $('styleDialog').showModal();
 try{styleConversation=await call('digestStyle');renderStyleConversation();}
 catch(error){$('styleStatus').textContent=error.report?.message||error.message;syncStyleControls();}
}
function refreshEngineControls(){
 const local=$('settingEngine').value==='lmStudio';
 $('lmStudioOptions').hidden=!local;$('codexTest').hidden=local;
}
function setModels(models,selected){
 const select=$('lmStudioModel');
 clear(select);
 const none=el('option','','Choose a chat model');none.value='';select.append(none);
 for(const name of models.length?models:selected?[selected]:[]){
  const option=el('option','',name);option.value=name;select.append(option);
 }
 select.value=models.includes(selected)||(!models.length&&selected)?selected:models[0]||'';
}
async function refreshModels(){
 const address=$('lmStudioHost').value.trim(),selected=$('lmStudioModel').value,button=$('refreshModels');
 if(button.disabled)return;
 button.disabled=true;
 $('modelStatus').textContent='Checking local server…';
 try{
  const models=await call('models',address);
  if(address!==$('lmStudioHost').value.trim())return;
  setModels(models,models.includes(selected)?selected:'');
  $('modelStatus').textContent=models.length?`Found ${models.length} chat model(s).`:'No chat models found. Download one in LM Studio.';
 }catch(error){
  $('modelStatus').textContent=error.report?.message||error.message;
  throw error;
 }finally{button.disabled=false;}
}
async function saveSettings(){
 const patch={automatic:$('automatic').checked,summaryLanguage:$('summaryLanguage').value,followUp:$('settingEngine').value,
  lmStudioHost:$('lmStudioHost').value.trim(),lmStudioModel:$('lmStudioModel').value,codexModel:$('codexModel').value.trim()};
 const s=await call('saveSettings',patch);
 state.settings=s;renderDiscussion({reloadChat:false});return s;
}
document.addEventListener('DOMContentLoaded',async()=>{
 state=await call('snapshot');render();
 document.addEventListener('selectionchange',()=>{const sel=window.getSelection();const anchor=sel?.anchorNode?.parentElement?.closest('.paper'),focus=sel?.focusNode?.parentElement?.closest('.paper');const word=reading.term(sel?.toString());jargonSelection=anchor&&anchor===focus&&word?{paper:anchor.dataset.paperId,term:word}:null;$('jargonAction').hidden=!jargonSelection;});
 $('explainJargon').onmousedown=e=>e.preventDefault();
 $('explainJargon').onclick=async()=>{const selection=jargonSelection;if(!selection)return;try{const result=await call('explainJargon',selection.paper,selection.term);notify(result.term+': '+result.explanation);window.getSelection()?.removeAllRanges();}catch{}};
 renderError();window.biodesk.onChange(next=>{const previous=state,was=previous?.issues?.length||0;state=next;if(previous)renderStateChange(previous,next);else {render();renderError();}if(next.issues.length>was&&!selectedDate)openIssue(next.issues[0].date).catch(()=>{});});
 $('editInterests').onclick=showInterests;
 $('closeInterests').onclick=()=>$('interestsDialog').close();
 $('interestFilter').onchange=renderList;
 $('clearInterests').onclick=()=>{
  for(const box of $('researchFields').querySelectorAll('input'))box.checked=false;
  $('researchTopics').value='';
 };
 $('interestsForm').onsubmit=async event=>{
  event.preventDefault();
  const fields=[...$('researchFields').querySelectorAll('input:checked')].map(box=>box.value);
  const submit=event.submitter;
  if(submit)submit.disabled=true;
  try{
   state.settings=await call('saveSettings',{researchInterests:{fields,topics:$('researchTopics').value}});
   $('interestsDialog').close();renderList();renderReader();notify('Research interests saved.');
  }catch{}finally{if(submit)submit.disabled=false;}
 };
 $('closeError').onclick=()=>{$('errorPanel').hidden=true;};
 $('settingsButton').onclick=showSettings;$('onboardSettings').onclick=showSettings;$('closeSettings').onclick=()=>$('settingsDialog').close();$('saveSettings').onclick=async()=>{try{await saveSettings();$('settingsDialog').close();notify('Settings saved.');}catch{}};
 $('openStyle').onclick=showStyle;
 $('closeStyle').onclick=()=>$('styleDialog').close();
 $('styleAdvice').oninput=syncStyleControls;
 $('cancelStyle').onclick=()=>call('cancel').catch(()=>{});
 $('styleForm').onsubmit=async event=>{
  event.preventDefault();
  const advice=$('styleAdvice').value.trim();
  if(!advice||styleRequest||state.busy)return;
  styleRequest=true;
  $('styleStatus').textContent='Preparing a style suggestion…';
  syncStyleControls();
  try{
   styleConversation=await call('proposeDigestStyle',advice);
   $('styleAdvice').value='';
   $('styleStatus').textContent='';
   renderStyleConversation();
  }catch(error){$('styleStatus').textContent=error.report?.message||error.message;}
  finally{styleRequest=false;syncStyleControls();}
 };
 $('applyStyle').onclick=async()=>{
  try{styleConversation=await call('applyDigestStyle');renderStyleConversation();$('styleStatus').textContent='Style applied to future digests.';}
  catch(error){$('styleStatus').textContent=error.report?.message||error.message;}
 };
 $('resetStyle').onclick=async()=>{
  if(!confirm('Reset the conversation and clear its presentation preferences?'))return;
  try{styleConversation=await call('resetDigestStyle');renderStyleConversation();$('styleStatus').textContent='Style conversation reset.';}
  catch(error){$('styleStatus').textContent=error.report?.message||error.message;}
 };
 $('search').oninput=e=>{search=e.target.value.toLowerCase().trim();cancelAnimationFrame(searchFrame);searchFrame=requestAnimationFrame(renderList);};document.querySelectorAll('.filters button').forEach(b=>b.onclick=()=>setArchiveFilter(b.dataset.filter));
 $('readButton').onclick=async()=>{const d=issue();if(!d)return;try{state=await call('markRead',d.date,!state.reader.read.includes(d.date));render();}catch{}};$('bookmarkButton').onclick=async()=>{const d=issue();if(!d)return;try{state=await call('bookmark',d.date,!state.reader.bookmarked.includes(d.date));render();}catch{}};
 $('paperSelect').onchange=e=>{selectedPaper=e.target.value;loadChat();};$('engineSelect').onchange=async e=>{try{state.settings=await call('saveSettings',{followUp:e.target.value});renderDiscussion({reloadChat:false});}catch{}};
 $('sendButton').onclick=async()=>{const q=$('question').value.trim();if(!q||!selectedPaper)return;try{$('sendButton').disabled=true;messages=await call('ask',selectedPaper,q);$('question').value='';renderChat();}catch{}finally{syncControls();}};
 $('question').onkeydown=e=>{if(e.key==='Enter'&&(e.ctrlKey||e.metaKey))$('sendButton').click();};
 $('importButton').onclick=async()=>{try{const date=await call('importIssue');if(date){$('search').value='';search='';$('interestFilter').checked=false;setArchiveFilter('imported');await openIssue(date);}}catch{}};$('exportButton').onclick=async()=>{const d=issue();if(d)try{await call('exportIssue',d.date);notify('Issue exported.');}catch{}};
 $('generateButton').onclick=async()=>{try{const d=await call('generate');await openIssue(d.date);}catch{}};$('cancelButton').onclick=()=>call('cancel').catch(()=>{});
 $('connectButton').onclick=async()=>{try{$('codexStatus').textContent='Checking…';const r=await call('connectCodex');$('codexStatus').textContent=r.detail||'Connected';}catch{$('codexStatus').textContent='Connection failed · see message';}};
 $('loginButton').onclick=async()=>{try{notify(await call('loginCodex'));}catch{}};
 $('chooseCodex').onclick=async()=>{try{state.settings=await call('chooseCodex');$('codexPath').textContent=state.settings.codexPath||'Auto-discover Codex';}catch{}};
 $('openLibrary').onclick=()=>call('openLibrary').catch(()=>{});
 $('settingEngine').onchange=()=>{refreshEngineControls();if($('settingEngine').value==='lmStudio')refreshModels().catch(()=>{});};$('refreshModels').onclick=()=>refreshModels().catch(()=>{});
 $('testEngine').onclick=$('testCodexFollowUp').onclick=async()=>{try{await saveSettings();const answer=await call('testEngine');notify('Engine answered: '+String(answer).slice(0,180));}catch{}};
});
