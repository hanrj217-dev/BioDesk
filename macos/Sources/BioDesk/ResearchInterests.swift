import Foundation

enum ResearchField: String, CaseIterable, Codable, Identifiable {
    case molecular = "Molecular biology"
    case cell = "Cell biology"
    case genetics = "Genetics & genomics"
    case epigenetics = "Epigenetics & gene regulation"
    case biochemistry = "Biochemistry & structural biology"
    case cancer = "Cancer biology"
    case immunology = "Immunology"
    case neuroscience = "Neuroscience"
    case microbiology = "Microbiology & virology"
    case development = "Development & stem cells"
    case plant = "Plant biology"
    case synthetic = "Synthetic biology & bioengineering"
    case computational = "Computational & systems biology"
    case evolution = "Evolution & ecology"
    case metabolism = "Metabolism & physiology"
    case aging = "Aging & disease"

    var id: String { rawValue }

    var searchTerms: [String] {
        let aliases: [String]
        switch self {
        case .molecular: aliases = ["molecular biology", "rna biology", "rna processing", "dna repair", "dna replication", "translation", "molecular mechanisms"]
        case .cell: aliases = ["cell biology", "cellular biology", "cell signaling", "cell signalling", "cell division", "membrane trafficking", "organelle", "organelles", "autophagy", "cytoskeleton", "mechanobiology"]
        case .genetics: aliases = ["genetics", "genomics", "genome editing", "genetic screening", "crispr", "genome stability"]
        case .epigenetics: aliases = ["epigenetics", "epigenomics", "epigenome", "gene regulation", "chromatin", "methylation", "transcriptional regulation", "enhancer"]
        case .biochemistry: aliases = ["biochemistry", "structural biology", "chemical biology", "protein structure", "protein folding", "enzymology", "biophysics"]
        case .cancer: aliases = ["cancer", "oncology", "tumor", "tumour", "carcinoma", "melanoma", "leukemia", "metastasis"]
        case .immunology: aliases = ["immunology", "immunity", "immune", "immunotherapy", "t cell", "t cells", "b cells", "inflammation", "immunometabolism"]
        case .neuroscience: aliases = ["neuroscience", "neurobiology", "neurodevelopment", "neuroimmunology", "neurons", "synaptic", "brain", "myelin"]
        case .microbiology: aliases = ["microbiology", "virology", "microbiome", "microbial", "bacterial", "virus", "viral", "phage", "pathogen", "infectious disease"]
        case .development: aliases = ["developmental biology", "embryogenesis", "stem cell", "stem cells", "regeneration", "developmental neurobiology", "differentiation", "gametogenesis"]
        case .plant: aliases = ["plant biology", "plant science", "plant developmental biology", "arabidopsis", "chloroplast", "plant microbiome", "flowering plants", "crop"]
        case .synthetic: aliases = ["synthetic biology", "bioengineering", "biotechnology", "metabolic engineering", "protein design", "protein engineering", "biomanufacturing", "cell free", "gene delivery"]
        case .computational: aliases = ["computational biology", "systems biology", "bioinformatics", "systems genetics", "machine learning", "computational pathology", "single cell methods", "network modeling"]
        case .evolution: aliases = ["evolution", "evolutionary", "ecology", "ecological", "biodiversity", "comparative genomics"]
        case .metabolism: aliases = ["metabolism", "physiology", "mitochondrial biology", "metabolic", "immunometabolism", "nutrient signaling"]
        case .aging: aliases = ["aging", "ageing", "senescence", "geroscience", "disease modeling", "neurodegeneration"]
        }
        return [rawValue] + aliases
    }
}

struct ResearchInterests: Codable, Equatable {
    var fields: Set<ResearchField> = []
    var customTopics = ""

    var fieldNames: [String] {
        ResearchField.allCases.filter(fields.contains).map(\.rawValue)
    }

    var topics: [String] {
        var seen = Set<String>()
        return customTopics.components(separatedBy: CharacterSet(charactersIn: ",，;；\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !Self.normalized($0).isEmpty && seen.insert(Self.normalized($0)).inserted }
    }

    var isActive: Bool { !fields.isEmpty || !topics.isEmpty }

    var summary: String {
        guard isActive else { return "All biology" }
        return (fieldNames + topics).joined(separator: " · ")
    }

    func localizedSummary(in language: SummaryLanguage) -> String {
        guard isActive else { return language.ui("All biology") }
        return (fieldNames.map { language.ui($0) } + topics).joined(separator: " · ")
    }

    // Field matching uses the central metadata rather than incidental mentions
    // in long background sections. Specific topics can match the saved summary.
    func matchingLabels(for paper: Paper) -> [String] {
        guard isActive else { return [] }
        let metadata = Self.normalized(paper.field + " " + paper.title)
        let fieldMatches = ResearchField.allCases.filter { field in
            fields.contains(field) && field.searchTerms.contains { Self.contains($0, in: metadata) }
        }.map(\.rawValue)
        guard !topics.isEmpty else { return fieldMatches }
        let searchText = Self.normalized([paper.field, paper.title, paper.system, paper.methods, paper.sections.map(\.body).joined(separator: " ")].joined(separator: " "))
        return fieldMatches + topics.filter { Self.contains($0, in: searchText) }
    }

    func matches(_ paper: Paper) -> Bool {
        !isActive || !matchingLabels(for: paper).isEmpty
    }

    func matches(_ digest: Digest) -> Bool {
        !isActive || digest.papers.contains(where: { matches($0) })
    }

    static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .joined(separator: " ")
    }

    static func contains(_ term: String, in normalizedText: String) -> Bool {
        let term = normalized(term)
        return !term.isEmpty && (" " + normalizedText + " ").contains(" " + term + " ")
    }
}
