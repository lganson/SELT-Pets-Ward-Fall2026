# GitLab Issue Automation Guide: From Markdown to GitLab Issues

> **Purpose:** Step-by-step strategies to automatically convert your markdown user stories in `planning/sprints/` into tracked GitLab Issues.

---

## Overview

Each user story file in `planning/sprints/` adheres directly to `.gitlab/issue_templates/default.md`. There are three simple, effective methods to batch-import these stories into GitLab:

1. **Ruby Script / Rake Task using the GitLab REST API** (Recommended — native to your Rails stack)
2. **GitLab CLI (`glab`) Batch Shell Script**
3. **CSV Export & GitLab Web UI Import**

---

## Method 1: Automated Ruby Script via GitLab REST API (Recommended)

Since your project is built with Ruby on Rails, you can run a standalone Ruby script that parses each `.md` file and calls GitLab's REST API.

### 1. Requirements
- A GitLab **Personal Access Token** (or Project Access Token) with `api` scope.
  *(Generate one in GitLab: **User Settings** $\rightarrow$ **Access Tokens** $\rightarrow$ Check `api`)*
- Your GitLab **Project ID** or URL-encoded path (e.g. `engr-classes/selt2026fall/project/team3`).

### 2. The Script Architecture (`scripts/import_gitlab_issues.rb`)

```ruby
# scripts/import_gitlab_issues.rb
# Usage:
#   GITLAB_TOKEN="your_token_here" ruby scripts/import_gitlab_issues.rb

require "net/http"
require "json"
require "uri"

GITLAB_HOST = "https://research-git.uiowa.edu"
PROJECT_ID  = "engr-classes%2Fselt2026fall%2Fproject%2Fteam3" # Or numeric project ID
TOKEN       = ENV.fetch("GITLAB_TOKEN") { abort("Please set GITLAB_TOKEN environment variable.") }

def create_issue(title, description, labels)
  uri = URI("#{GITLAB_HOST}/api/v4/projects/#{PROJECT_ID}/issues")
  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = (uri.scheme == "https")

  request = Net::HTTP::Post.new(uri.path, {
    "PRIVATE-TOKEN" => TOKEN,
    "Content-Type"  => "application/json"
  })

  request.body = {
    title: title,
    description: description,
    labels: labels.join(",")
  }.to_json

  response = http.request(request)
  if response.code.to_i.between?(200, 201)
    issue = JSON.parse(response.body)
    puts " Successfully created issue ##{issue['iid']}: #{title}"
  else
    puts "❌ Failed to create '#{title}': #{response.code} #{response.body}"
  end
end

# Iterate through all sprint folders
Dir.glob("planning/sprints/*/*.md").sort.each do |filepath|
  next if filepath.end_with?("USER_STORY_TEMPLATE.md")

  content = File.read(filepath)
  # Extract sprint name from folder (e.g. sprint_1 -> Sprint 1)
  sprint_folder = File.basename(File.dirname(filepath))
  sprint_label  = sprint_folder.tr("_", " ").capitalize

  # Parse multiple user stories if separated by '---'
  stories = content.split(/^---\s*$/).map(&:strip).reject(&:empty?)

  stories.each do |story|
    # Extract title from "## User Story X: Title" or top-level heading
    title_match = story.match(/^##\s+(?:User Story\s*\d*:\s*)?(.+)$/m)
    next unless title_match

    title = title_match[1].strip
    labels = ["User Story", sprint_label]

    # Extract quick-action labels if present at bottom (e.g., /label ~"Authentication")
    story.scan(/~"([^"]+)"/).each { |lbl| labels << lbl.first }
    labels.uniq!

    puts "Publishing: #{title} [#{labels.join(', ')}]..."
    create_issue(title, story, labels)
    sleep 0.5 # Avoid API rate-limiting
  end
end
```

---

## Method 2: Using the Official GitLab CLI (`glab`)

If team members have the official `glab` CLI installed:

1. **Install `glab`:**
   ```bash
   winget install GitLab.glab   # Windows
   # or brew install glab       # macOS
   ```
2. **Authenticate with your GitLab instance:**
   ```bash
   glab auth login --hostname research-git.uiowa.edu
   ```
3. **Batch Create Script (PowerShell example):**
   ```powershell
   Get-ChildItem -Path "Planning/sprints/*/*.md" | ForEach-Object {
       $fileContent = Get-Content $_.FullName -Raw
       $title = $_.BaseName.Replace("_", " ")
       glab issue create --title $title --description $fileContent --label "User Story"
   }
   ```

---

## Method 3: CSV Export & GitLab Web UI Import (Zero Coding)

GitLab has built-in CSV issue import (**Issues** $\rightarrow$ **Actions (three dots)** $\rightarrow$ **Import CSV**):

1. A lightweight Ruby script can convert all `planning/sprints/*/*.md` files into a single `gitlab_issues.csv` with columns:
   ```csv
   Title,Description,Labels,Milestone
   "User Registration & Profile Initialization","**As a pet owner...**","User Story,Sprint 1,Authentication","Sprint 1"
   "Secure Login & Session Duration","**As a registered user...**","User Story,Sprint 1,Authentication","Sprint 1"
   ```
2. In GitLab: Go to your project repository $\rightarrow$ **Issues** $\rightarrow$ Click **Import CSV** $\rightarrow$ Upload the generated file. All issues, descriptions, Gherkin code blocks, and checkboxes will be created instantly.

---

## Recommended Workflow When Ready to Execute

1. Hold the team story points estimation meeting.
2. Update the `Story Points: [X]` in the markdown files with your team's consensus (1, 2, 3, 5, or 8).
3. Run the automated import script to populate the GitLab issue board before Sprint 1 begins on Nov 2!
