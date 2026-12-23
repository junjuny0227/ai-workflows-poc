Review the pull request described in `.ai-in/` using the `review-pr` skill in this repository
(`.claude/skills/review-pr/SKILL.md`), in its unattended mode. Follow `.review/review_guide.md`.
Do not edit any source files. Your only output is `.ai-out/review.json`.
Earlier inline review comments are in `.ai-in/existing-comments.json` with a status (`open`, `applied`, `declined`).
Do not repeat those. Anything else that is still wrong in the code must become an inline comment from you, even if a
reply or summary mentioned it: only inline comments are handed to the author's fix step.
