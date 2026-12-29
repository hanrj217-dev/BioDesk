'use strict';
const {contextBridge,ipcRenderer}=require('electron');
const methods=['snapshot','openIssue','markRead','bookmark','chat','ask','explainJargon','generate','cancel','settings','saveSettings','connectCodex','loginCodex','chooseCodex','models','testEngine','digestStyle','proposeDigestStyle','applyDigestStyle','resetDigestStyle','importIssue','exportIssue','openLink','openLibrary'];
async function invoke(name,args){
 const response=await ipcRenderer.invoke('biodesk:'+name,...args);
 if(response&&response.ok===false){
  const error=new Error(response.error?.summary||response.error?.message||'Paperase action failed.');
  error.report=response.error;
  throw error;
 }
 return response&&response.ok===true?response.value:response;
}
const api=Object.fromEntries(methods.map(name=>[name,(...args)=>invoke(name,args)]));
api.onChange=handler=>{if(typeof handler!=='function')return()=>{};const listener=(_event,state)=>handler(state);ipcRenderer.on('biodesk:change',listener);return()=>ipcRenderer.removeListener('biodesk:change',listener);};
contextBridge.exposeInMainWorld('biodesk',Object.freeze(api));
