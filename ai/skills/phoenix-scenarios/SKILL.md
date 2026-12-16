---
name: phoenix-scenarios
description: Write and run webship-js scenarios for a Phoenix app in the Webship Workspace with the Phoenix step pack (`@webship-js/phoenix-steps`) — the phrases of the pack by area (the page ready, live or not and its connection to the server, fields checked as they are typed, forms and the errors beside each field, flash messages, the records of a list, the security token of forms and links, the login with a password or a link sent by email, the session and its cookie, the pages that need a login, the error pages), the handles of the users registry, and the workspace command that runs them in the app's container. Use when asked to "write a scenario for this Phoenix app", "test the registration refusals", "which step is there for a field's error", "add a feature for the product list", or when a `.feature` file of a Phoenix project is being written or fixed.
argument-hint: '<app> [what to cover]'
---

# phoenix-scenarios

Scenarios for a Phoenix app in a Webship Workspace (`~/workspace`, container-based, DDEV by default),
written from the steps of [`@webship-js/phoenix-steps`](https://github.com/webship/phoenix-steps) and of
[webship-js](https://github.com/webship/webship-js) itself, and run in the app's container by the
workspace's own command. It comes with the Phoenix plugin (`@webship.co/workspace-phoenix`), like the
builder (`cmd-phoenix-project.sh`), the mix tool (`cmd-tools-phoenix-mix.sh`) and the agents
`phoenix-site-builder` and `phoenix-tester`.

## Where everything is

| What | Where |
| --- | --- |
| The app | `~/workspace/<folder>/<app>`, at `https://<app>.ddev.site`, its mail at `https://<app>.ddev.site:8026` (`<folder>` is a sites folder: `dev`, `test`, `sandboxes`, `demos`) |
| Its code | `<app>/site/` (which pages: `<app>/.ddev/phoenix-views`, `live` or `controller`) |
| The suite's configuration | `<app>/cucumber.js`: the step definitions it loads, the tags, the users registry (`worldParameters.users`), the session settings (`worldParameters.session`), the mailbox (`worldParameters.mailUrl`) |
| The features | `<app>/tests/features/*.feature` (`site.feature` is the first one the setup wrote) |
| The pack's steps | `<app>/node_modules/@webship-js/phoenix-steps/tests/step-definitions/*.steps.js` |
| webship-js's steps | `<app>/node_modules/webship-js/tests/step-definitions/*.js` |
| The reports | `<app>/tests/reports/` |

## The order of work

1. **Make sure the testing stack is there.** From the sites folder:
   ```bash
   cd ~/workspace/<folder>
   bash cmd-tools-testing.sh <app>
   ```
   It adds webship-js, the step pack, the tags, the users registry, the session settings, the mailbox
   and `tests/features/site.feature`. It is safe to run again: it adds what is missing and keeps what was
   changed.
2. **Read the installed steps before writing a phrase.** They are the source of truth: the pack moves,
   and a phrase from memory is a guess.
   ```bash
   grep -hE "^(Given|When|Then)\(" <app>/node_modules/@webship-js/phoenix-steps/tests/step-definitions/*.steps.js
   ```
3. **Look at the page in the Playwright MCP browser first**, in a tab of your own, as the account of
   the scenario: what it shows, what it does while it connects or sends a form, the exact messages.
4. **Match every step, then run**, narrow first:
   ```bash
   bash cmd-tools-testing.sh <app> --dry-run --path tests/features/<name>.feature
   bash cmd-tools-testing.sh <app> --run --path tests/features/<name>.feature
   ```

## The phrases, by area

### The page

```gherkin
When I open "/products"
When I wait for the page to be ready
Then the page should be a live page
Then the page should be connected to the server
When the page loses its connection to the server
Then the page should say that it lost its connection
When the page connects to the server again
Then the app should be served as a production build
Then the development tools should not be served
When I follow the link "New Product" without a full page reload
When I follow the link "Settings" with a full page reload
```

### Forms

```gherkin
When I change the field "Name" to ""
When I send the form with "Save Product"
Then the form should have been sent back to me
Then the form should have been sent without a full page reload
Then the field "Name" should show the error "can't be blank"
Then the field "Price" should show no error
Then the fields should show these errors only:
Then the field "Email" should still hold "administrator@example.com"
Then the field "Password" should be empty again
Then I should see the message "Product created successfully"
Then the message "Invalid email or password" should be shown only once
When I close the message "Invalid email or password"
```

### The records of a list

```gherkin
Then the list should show the record "Webship test product"
When I open the record "Webship test product"
When I press "Edit" in the record "Webship test product"
When I press "Delete" in the record "Webship test product" and confirm
Given I open "/products/new" in a second page
When I switch to the second page
When I switch back to the first page
When I note the page as it is now
Then the page should not have been loaded again
```

### The protections

```gherkin
Then every form of the page should carry a security token
When I use the link "Log out" with an expired security token
Then I should be on an error page with the status 403
Then the session cookie should be kept from scripts and sent over HTTPS only
```

### The session and the mail

```gherkin
Given I am a logged in user with the "editor" user
When I log in as "administrator" with the login form
When I log in with the email "editor@example.com" and the password "wrong-password"
When I fill in the login form as "editor"
When I ask for a login link for "editor"
Then an email with the subject "Log in instructions" should be sent to "editor"
Then no email should be sent to "nobody@example.com"
When I follow the link of the latest email to "editor"
Then the login should be remembered on this device
When I log out
Then I should be logged in as "editor"
Then the page "/products" should ask for a login
Then the page "/users/register" should send me to "/"
```

### The error pages

```gherkin
Then I should be on a 404 page
Then I should be on an error page with the status 500
Then the page should not show the details of the error
Then the debug page should name the error "The test app failed on purpose"
```

## What apps do that a scenario meets

- A live page joins the server after it loads; a step waits for that, and for every event the page sent.
- A live form shows the error of a field only once the field was used: change it, or send the form.
- The login form checks its fields over the socket, then the browser posts it; `I send the form with`
  waits for both.
- The flash messages are toasts in a corner; a message can lie over the navigation, and the steps close
  it before they click what is under it.
- The login page sends a login link to any address with the same words; only an account gets mail.
- A record made in another page of the same account shows on a live list without a reload.
- A form or a link with an expired security token is answered with 403 "Forbidden"; the session stays.

## Rules

- **Never create an account in a suite.** The accounts are in the app before the suite runs; the
  registration form is tested through its refusals only.
- **What a scenario makes, it deletes**: a product made in a scenario is deleted in it.
- **No password in a feature file**, except where a wrong password is the subject.
- **No platform name in a step phrase**: `I send the form with "Save Product"`, never a phrase that names
  the framework or its libraries. The same holds for a custom step.
- **A custom step is the last resort**: look in the pack and in webship-js first, write it in
  `<app>/tests/step-definitions/` with a comment block and examples, and say it may belong in the pack.
- **Everything runs in the container**, through `cmd-tools-testing.sh`. Never `npx cucumber-js` or `npx
  playwright` on the host.
- **A failing scenario is a result.** No `@wip`, no longer timeout, no looser assertion to turn a run
  green: say what the app did.

## Examples that run

`examples/` holds three features that pass on an app built with `bash cmd-phoenix-project.sh <app>
--install --add-users` (live pages, the default), and leave it as they found it. Copy one into the suite
and run it:

- `examples/session.feature`: the login form, a login link sent by email, the pages that need a login, the logout.
- `examples/forms.feature`: a field checked as it is typed, the errors of each field, a record made and deleted.
- `examples/protections.feature`: the security token of every form, an expired token refused, the session cookie.

```bash
cp ~/workspace/ai-skills/phoenix-scenarios/examples/forms.feature ~/workspace/<folder>/<app>/tests/features/
cd ~/workspace/<folder>
bash cmd-tools-testing.sh <app> --run --path tests/features/forms.feature
```

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Phoenix.** Start with `ch07-waiting-dynamic-content.md` (waiting on the app's own signals, never
  on a clock), `ch10-authentication-authorization.md` (logins, sessions and protected pages) and
  `ch21-when-tests-go-bad.md` (flaky, brittle and slow scenarios).
