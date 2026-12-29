# Privacy

**Local storage.** Paperase keeps saved issues, follow-up history, reading state, highlights, style conversations, approved preferences, and diagnostics in your user account. Settings links to the library. Back up that folder before removing app data. Review diagnostic logs before sharing them publicly.

**Codex.** Paperase uses the official Codex CLI and your own account. Daily digest requests include research interests, workflow instructions, and recent paper identifiers for deduplication. Codex follow-up requests include the selected paper summary, your question, and relevant conversation history. These requests are processed by Codex and are subject to [OpenAI’s privacy policy](https://openai.com/policies/privacy-policy/) and your account settings. Codex manages its own sign-in credentials. When the language change translates an open issue, Paperase sends its saved digest text to Codex. Paperase stores each translation as a separate file in the local library and keeps the original issue.

**Digest Style.** When you send advice, Paperase sends it to Codex along with the current workflow, style preferences, and recent style conversation. Codex returns a suggestion for you to review. Approved presentation preferences accompany future digests.

**Guided and Focused reading on macOS.** These views use saved digest text on your Mac. Your default and per-paper reading modes are stored in your local library.

**LM Studio.** When selected for follow-ups, Paperase sends the question and paper context to LM Studio over a loopback address. For on-device inference, use a downloaded model and keep LM Link disabled. Daily digest generation still uses Codex.

**External links.** Opening a source link takes you to the publisher or other source in your browser. That site handles its own privacy settings.
