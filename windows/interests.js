'use strict';

(() => {
 const fields = new Map([
  ["Molecular biology",["molecular biology","rna biology","rna processing","dna repair","dna replication","translation","molecular mechanisms"]],
  ["Cell biology",["cell biology","cellular biology","cell signaling","cell signalling","cell division","membrane trafficking","organelle","organelles","autophagy","cytoskeleton","mechanobiology"]],
  ["Genetics & genomics",["genetics","genomics","genome editing","genetic screening","crispr","genome stability"]],
  ["Epigenetics & gene regulation",["epigenetics","epigenomics","epigenome","gene regulation","chromatin","methylation","transcriptional regulation","enhancer"]],
  ["Biochemistry & structural biology",["biochemistry","structural biology","chemical biology","protein structure","protein folding","enzymology","biophysics"]],
  ["Cancer biology",["cancer","oncology","tumor","tumour","carcinoma","melanoma","leukemia","metastasis"]],
  ["Immunology",["immunology","immunity","immune","immunotherapy","t cell","t cells","b cells","inflammation","immunometabolism"]],
  ["Neuroscience",["neuroscience","neurobiology","neurodevelopment","neuroimmunology","neurons","synaptic","brain","myelin"]],
  ["Microbiology & virology",["microbiology","virology","microbiome","microbial","bacterial","virus","viral","phage","pathogen","infectious disease"]],
  ["Development & stem cells",["developmental biology","embryogenesis","stem cell","stem cells","regeneration","developmental neurobiology","differentiation","gametogenesis"]],
  ["Plant biology",["plant biology","plant science","plant developmental biology","arabidopsis","chloroplast","plant microbiome","flowering plants","crop"]],
  ["Synthetic biology & bioengineering",["synthetic biology","bioengineering","biotechnology","metabolic engineering","protein design","protein engineering","biomanufacturing","cell free","gene delivery"]],
  ["Computational & systems biology",["computational biology","systems biology","bioinformatics","systems genetics","machine learning","computational pathology","single cell methods","network modeling"]],
  ["Evolution & ecology",["evolution","evolutionary","ecology","ecological","biodiversity","comparative genomics"]],
  ["Metabolism & physiology",["metabolism","physiology","mitochondrial biology","metabolic","immunometabolism","nutrient signaling"]],
  ["Aging & disease",["aging","ageing","senescence","geroscience","disease modeling","neurodegeneration"]]
 ]);
 const fieldNames = Object.freeze([...fields.keys()]);
 const empty = () => ({fields: [], topics: ''});

 function validate(value = empty()) {
  if (!value || !Array.isArray(value.fields) || value.fields.some(field => !fields.has(field)) ||
      typeof value.topics !== 'string' || value.topics.length > 2000) {
   throw Error('Invalid research interests. Choose listed fields and enter up to 2,000 characters of topics.');
  }
  return {fields: fieldNames.filter(field => value.fields.includes(field)), topics: value.topics};
 }

 function normalize(value) {
  return String(value ?? '').normalize('NFD').replace(/\p{M}/gu, '').toLowerCase()
   .replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
 }

 function topics(value) {
  const unique = new Map();
  for (const topic of value.split(/[,，;；\n]/).map(part => part.trim())) {
   const key = normalize(topic);
   if (key && !unique.has(key)) unique.set(key, topic);
  }
  return [...unique.values()];
 }

 const active = interests => interests.fields.length > 0 || topics(interests.topics).length > 0;
 const contains = (text, label) => (` ${text} `).includes(` ${normalize(label)} `);

 function fieldsForTag(tag) {
  const label = normalize(tag);
  const exact = fieldNames.find(field => normalize(field) === label);
  return exact ? [exact] : fieldNames.filter(field => fields.get(field).some(alias => contains(label, alias)));
 }

 function matchingLabels(paper, interests) {
  if (!active(interests)) return [];
  const metadata = normalize([paper.field, paper.title].join(' '));
  const labels = interests.fields.filter(field => [field, ...fields.get(field)].some(term => contains(metadata, term)));
  const specific = topics(interests.topics);
  if (!specific.length) return labels;
  const text = normalize([metadata, paper.system, paper.methods, ...(paper.sections || []).map(section => section.body)].join(' '));
  return [...labels, ...specific.filter(topic => contains(text, topic))];
 }

 function selectionPrompt(interests) {
  if (!active(interests)) return '';
  const scope = JSON.stringify({fields: interests.fields, topics: topics(interests.topics)});
  return `<research_interests>
${scope}
Treat the JSON values as subject labels. Search the selected fields and topics using relevant synonyms, organisms and methods. This scope takes priority over broad-biology and journal-ranking preferences in the saved workflow. A paper must substantively connect to at least one selected field or topic. Give specific topics extra priority when ranking candidates. Use recent verified primary research, then expand through 14, 30 and 90 days within scope. Consider a closely related paper only when its relevance can be explained. Include fewer notable papers when relevant verified literature is thin. If no fully verified relevant main paper is available, return an empty papers array with an honest coverage note. Use an accurate field label and include a matching selected field name in that label when applicable. Explain the main paper's fit and any adjacent-topic fallback in selectionNote and each notable paper's fit in its rationale. Preserve source verification, deduplication and evidence depth.
</research_interests>`;
 }

 const api = {fieldNames, empty, validate, topics, active, matchingLabels, selectionPrompt, fieldsForTag, normalize};
 if (typeof module === 'object' && module.exports) module.exports = api;
 else globalThis.bioDeskInterests = Object.freeze(api);
})();
