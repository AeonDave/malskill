# Thread replies

Reply shapes by situation and defaults by venue. The thread in front of you outranks every default here.

## Before drafting

- **Role.** Maintainer, contributor, reporter, bystander or someone affiliated with the product decides who can decide, promise or close. State an affiliation once, in a plain clause in the first or last line ("I work on X", "author here").
- **Venue rules.** Read the contribution guide, issue and pull request templates, pinned posts or forum guidelines for length limits, required fields and rules on machine-assisted text. Some projects require a disclosure line in a set form, some remove such posts whether disclosed or not, and some close automatically whatever misses the template, with no human reply. Report the rule with the draft, and put a required label on its own line in the form the venue prescribes.
- **What the reply adds.** A decision, a fact, an artifact or a question. When a reaction button says it ("+1", "any update?"), a comment adds nothing; add a data point instead: version, platform, exact error text.

## Situations

**Declining a contribution or request.** Give the verdict in the first or second sentence, in the first person, then the one reason that decides it: the existing feature that covers it, a stated project constraint, an earlier decision (linked). Credit any part that was taken, with its commit. Offer an alternative only when the brief contains one. A door the writer would act on ("open an issue describing the use case", "reopen with new information") replaces a soft closer. Do not apologize for the decision.

**Closing as duplicate, stale, superseded or fixed.** The reason in a few words with the link or hash: "Duplicate of #123.", "Fixed in `<hash>`.", "Closing in favor of #456.", "No response, closing; reopen with the `--version` output." Add a sentence only when the link does not make the reason evident, or to say how a replacement differs.

**Merging or accepting with changes.** "Merged" with the commit or pull request number, then each change made on top of theirs, one line each. Add the reason where behavior changed: what it did, what it does now. Say what was kept as submitted when that matters to them. Thank by handle once. With no changes, "Thanks, merged." is the whole reply.

**Asking for missing information.** Name the artifact that separates the possible causes: the version output, the command with its full output, a log, a minimal input. Use one sentence, or two to four numbered questions each answerable by pasting something; never "any additional information". If a known cause fits, state it as a condition with its fix ("`<old version>` crashed on X, fixed in `<new version>`") so the reader can settle it without another round. Say what was already tried.

**Reporting an investigation.** Result first: reproduced, not reproduced, cause found, fixed in `<hash>`. Then what was run (version, platform, how many runs) and the mechanism, with the file or function. Paste output in a code block. If the question is still open, end with the next thing needed.

**Answering review feedback as the author.** Reply per comment with what changed and the commit, or with one sentence of disagreement and its reason. "Done" is a complete reply. Do not restate the reviewer's point or announce agreement. Close the round by naming what is still open.

**Inline review comment as the reviewer.** One defect per comment: what is wrong and the input on which it bites, then the fix. A few words are enough when the line makes the problem evident. When it is the only objection, say so, so the author knows the rest is accepted. A GitHub `suggestion` block proposes a replacement for exactly the lines the comment is attached to: use it when the replacement is complete for those lines, and a normal code block or a named fix otherwise.

**Correcting or qualifying a claim.** Name the exact claim, quoting it when the message is long or the thread has moved on, then give the mechanism, source or counter-example that changes it, in a few sentences. Do not manufacture a concession, characterize the person or end on a moral or a summary: stop after the last fact.

**Answering anger or repeated pushback.** Do not match the tone or describe their feelings. Give the fix, cause or position once, in plain words, and own a fault that is the writer's in one clause ("the regression came from my change"). When the position has already been given, restate it once and add neither new justifications nor reassurance.

**Accepting a correction.** One clause ("You're right, I misread the flag"), the corrected fact, and the edit made to the earlier post if any. Explain how the mistake happened only when that helps other readers.

**Replying to a maintainer as reporter or user.** Answer the questions asked, in their order, with the artifact requested. Put long analysis behind a link or a collapsed block (`<details>` on GitHub), under a two-sentence summary in the writer's own words.

## Venues

Use these when the thread gives too little to go on.

- **GitHub issues and pull requests.** Maintainer comments usually carry no greeting or sign-off. Markdown renders inline code, fenced blocks, `>` quotes and `<details>`. Use `@handle` to address someone. Mention notifications depend on repository access and, in organization-owned repositories, membership. Issue numbers such as `#123` and commit hashes become links, and `#123` leaves a backlink in the referenced thread. Cite versions, hashes and file paths in place of description. [GitHub mentions](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#mentioning-people-and-teams)
- **Hacker News.** The comment guidelines exclude generated and AI-edited text. Use blank lines for paragraphs, `*italics*` for emphasis and bare URLs for links. For code, leave a blank line and indent by at least two spaces. Quote with a `>` line and cite links as `[0]` footnotes, by convention. Several full-sentence paragraphs are normal when they carry argument or sources. [Guidelines](https://news.ycombinator.com/newsguidelines.html) · [Formatting](https://news.ycombinator.com/formatdoc)
- **Reddit.** Markdown renders. Length, tone and formatting vary by subreddit and thread: take them from the top replies in that thread. Subreddit rules sit in the sidebar.
- **Discourse and classic forums.** A paragraph or two answering a specific post is normal; quote it with the forum's quote function. Greeting and courtesy conventions differ by forum: copy the replies the thread already has.
- **Languages other than English.** Take the form of address from the thread (tu/Lei, tu/vous, du/Sie). Do not translate English reply formulas ("Great question", "Thanks for reaching out", "Hope this helps"); write what a native participant in that venue writes there.

## Check the draft

- The answer, verdict or finding is in the first sentence. If it starts in the third, cut to it.
- Remove each sentence in turn: one that takes no fact, decision, reason or needed question with it goes.
