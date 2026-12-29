# Paperase

Formerly BioDesk. Paperase opens your existing library when you upgrade.

**A little more discovery, a little less scrolling.**

Biology moves fast. Between experiments, meetings, and the occasional stubborn Western blot, keeping up with new papers shouldn't feel like another full-time job.

Paperase is a desktop research reader that turns recent biology literature into a daily, personalized digest. Start with one paper worth a closer look, discover three more, then explore the questions that matter to your own research.

## Why Paperase?

- **Your science, your feed.** Pick research fields and enter your own topics, from chromatin biology to cell-free protein expression.
- **Dive into the evidence.** The featured paper gets a structured walkthrough of its experimental logic, methods, findings, controls, limitations, and implications. Each issue links back to the original literature.
- **Discover beyond your niche.** Three shorter paper highlights help you keep an eye on the wider world of biology.
- **Ask a follow-up.** Continue the discussion with Codex, or connect LM Studio for local-model follow-ups.
- **Look up field-specific terms.** Open the Field glossary in a paper, or select a term and choose Explain Jargon. Built-in definitions are available offline in English, Simplified Chinese, and Spanish.
- **Make the digest yours.** Choose the summary language under **Daily digest** in Settings. Open **Digest Style** to tell Codex how you like to read, then review and apply its suggestion.
- **Bring your own issues.** Import a Paperase JSON digest from the reader toolbar and find it under **Imported digest** in the archive.
- **Build a reading habit.** Schedule daily generation, save issues to your local library, highlight text, and filter past issues by your research interests.

Paperase is designed to help you decide which papers deserve your time. AI summaries can still contain errors, so check the original paper before relying on a claim.

## Download

| Platform | Download | Release notes and checksum |
| --- | --- | --- |
| macOS 13+ · Apple Silicon / Intel | [v0.8.1 macOS universal preview](https://github.com/hanrj217-dev/Paperase/releases/download/v0.8.1-preview.1/Paperase-macOS-universal-0.8.1-preview.zip) | [macOS notes](https://github.com/hanrj217-dev/Paperase/releases/tag/v0.8.1-preview.1) |
| Windows 11 · x64 | [v0.8.1 Windows portable preview](https://github.com/hanrj217-dev/Paperase/releases/download/v0.8.1-preview.1/Paperase-Windows-x64-0.8.1-preview.zip) | [Windows notes](https://github.com/hanrj217-dev/Paperase/releases/tag/v0.8.1-preview.1) |

Extract the ZIP and follow the included `START-HERE` guide. The macOS build is locally signed but not notarized; the Windows build is unsigned. Your operating system or institution may block these preview builds. Native Windows and Intel Mac testing is still pending.

## Your first issue in five steps

1. **Install Paperase.** On Mac, move `Paperase.app` to Applications. On Windows, extract the entire archive and open `Paperase.exe` inside the Paperase folder.
2. **Connect Codex.** Install the [official Codex CLI](https://developers.openai.com/codex/cli/), open Paperase Settings, sign in to your own Codex account, and select **Check connection**.
3. **Make it yours.** Open **Research interests** in the sidebar. Choose research fields and optionally enter custom topics. Leave them blank for a broader biology digest.
4. **Read and explore.** Select **Generate today's issue**, open the result in your library, and ask questions in the paper discussion panel.
5. **Keep it coming.** Enable automatic generation in Settings. Choose the days and time on macOS; on Windows, automatic generation runs at 9 a.m. local time. The app can catch up when you reopen it or your computer wakes.

Daily generation requires Codex and your own account; your account's usage limits apply. For optional local follow-ups, install [LM Studio](https://lmstudio.ai/), start its local server, and select a chat model in Paperase. Local follow-ups do not replace Codex for daily digests.

## Your library stays with you

Paperase stores issues, highlights, reading state, and discussion history on your computer. Use the library shortcut in Settings to back up your reading collection.

Codex processes daily generation and any Codex follow-up questions; with local LM Studio follow-ups, the question and paper context go to the local server (keep LM Link disabled for on-device inference). Read the [privacy details](PRIVACY.md) before using research material you cannot share externally.

## For developers

The macOS app is built with SwiftUI. The Windows app uses Electron. See [Building and releasing](release/RELEASING.md) for test commands, packaging, signing, and release verification.

---

**Made for curious biologists.** Better questions begin with better reading. If you find an issue or have an idea, share it in [GitHub Issues](https://github.com/hanrj217-dev/Paperase/issues).

### A more approachable reading experience

Choose **English**, **简体中文**, or **Español** under **Settings → Daily digest → Summary language** before generating a new digest. The preference is saved for automatic and manual generation; previous issues keep their original language and source metadata. The main paper starts with a shorter conceptual primer and a plain-language jargon glossary. Select a term in a paper and choose **Explain Jargon** (macOS right-click or Windows selection button); Paperase uses your chosen follow-up engine and adds the definition to that paper's local glossary. Citation and source coverage are grouped under the main paper instead of interrupting it.
