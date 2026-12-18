# Local Agent Rules (Personal Guardrails)

These rules apply locally for AI agents working in this repository:

## Strict Git & MCP Safety Guardrails
1. **Never commit directly to `main`**: Always ensure changes are made on a feature branch following the branch naming standard. Never commit or push directly to `main` without explicit human instruction.
2. **Never create a Merge Request autonomously**: Draft the MR description locally using the template (`.gitlab/merge_request_templates/default.md`), but do not push or create the MR on GitLab via the API/MCP unless explicitly asked by the user.
3. **Never accept or merge a Merge Request**: Merging to `main` or default branches must be done by human team members.
4. **Never post comments, discussions, or notes to Merge Requests or Issues autonomously**: All code reviews, review comments, draft discussions, and issue notes must be delivered to the human user in the chat/locally. The agent must never call GitLab MCP tools to post comments, notes, or discussions directly on GitLab unless explicitly instructed by the user.

## Code Review Workflow
- When performing a code review, the agent drafts the review comment locally in the conversation for the human reviewer to inspect, modify, and post to GitLab. The agent must never post review comments to GitLab itself.
