# Credits

Third-party and AI-generated assets used in Pets-Ward, with their sources.

## AI-Generated Icons

The role profile icons below were generated using ChatGPT (OpenAI) and are used in `app/helpers/profile_icons_helper.rb`, `app/views/profiles/`, and `app/views/accounts/show.html.erb`.

| Icon | Generator | Usage | Changes |
| ---- | --------- | ----- | ------- |
| Owner Profile Icon (person with paw) | ChatGPT (OpenAI) | Owner profile headers and rows | Inlined as SVG; cropped viewBox and sized with CSS |
| Sitter Profile Icon (person with heart) | ChatGPT (OpenAI) | Sitter/caretaker profile headers and rows | Inlined as SVG; cropped viewBox and sized with CSS |

## Third-Party SVG Icons

The attachment menu icons below are sourced from [SVG Repo](https://www.svgrepo.com/) and used in `app/views/chatbots/show.html.erb`.

| Icon | Author | Collection | License | Usage | Changes |
| ---- | ------ | ---------- | ------- | ----- | ------- |
| Dog SVG Vector | FortAwesome | Font Awesome Solid Icons | CC Attribution License | Pet Tips attach menu ("Your pets") | Inlined as SVG; colored via `currentColor` and sized with CSS |
| Image Picture SVG Vector | Catalin Fertu | Bigmug Interface Icons | CC Attribution License | Pet Tips attach menu ("Image") | Inlined as SVG; colored via `currentColor` and sized with CSS |
| Document SVG Vector | Konstantin Filatov | Gentlecons Interface Icons | CC Attribution License | Pet Tips attach menu ("File") | Inlined as SVG; colored via `currentColor` and sized with CSS |
| Trash SVG Vector | Dazzle UI | Dazzle Line Icons | CC Attribution License | Pet Tips chat history (delete a chat) | Inlined as SVG; stroke changed from black to `currentColor` (shown red via CSS); fixed width/height removed and sized with CSS |
