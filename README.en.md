# Gemini Mac CLI

[简体中文](README.md) · [Download for Apple Silicon](https://github.com/Morton-Wu-PM/gemini-mac-cli/releases/latest/download/Gemini-Mac-CLI-arm64.zip) · [Releases and checksums](https://github.com/Morton-Wu-PM/gemini-mac-cli/releases/latest)

Use the signed-in Gemini desktop app from your terminal or an existing Antigravity project. The Mac launcher includes the CLI and Node.js. No Google API key is needed.

**Requirements**　Apple Silicon, macOS 15+, and [Gemini for Mac](https://gemini.google/desktop/) with its interface set to **Simplified Chinese**. The automation relies on localized controls. Other interface languages may fail even if you ask questions in English.

## Try it

1. Sign in to Gemini, send a test question manually, and leave its main window open with an empty input. You can hide it with ⌘H.
2. Download the ZIP and SHA256SUMS from the same release. Run `shasum -a 256 -c SHA256SUMS` in the download directory. Unzip and drag Gemini Mac CLI.app to Applications. The app is locally signed and has no Apple notarization.
3. For terminal use, grant Terminal access in System Settings → Privacy & Security → Accessibility only if you trust the scripts it runs. Reopen Terminal and try the bundled CLI.

```sh
alias gemini-mac-cli='"/Applications/Gemini Mac CLI.app/Contents/Helpers/gemini-mac-cli"'
gemini-mac-cli --doctor
gemini-mac-cli --profile neon high 'Reply with the result of 12 times 23.'
```

Expect `input: true` and then `276`. Each standalone invocation starts a fresh temporary conversation.

## Use your existing Antigravity projects

Install [Antigravity](https://antigravity.google/download) in Applications. Save your work, wait for active tasks to finish, then open Gemini Mac CLI and click **原窗口 → Gemini Mac（终端）**. Confirm the restart and keep the new Terminal window open. Existing projects, chats and permissions remain available. Choose **独立窗口（终端）** for a separate profile instead.

Try a new chat with **No Project**. Ask it to remember 376 and add five. Then ask for twice the original number. Expect 381 and 752. For a coding task, start with a sample project and **Request Review**. Antigravity handles file edits and commands.

All model requests in the connected instance use the same local gateway. Switch models and thinking levels in the picker. To restore the default provider, click **恢复默认渠道** or fully quit with ⌘Q and reopen Antigravity normally. Tested with Antigravity 2.41.1.

**Privacy and limits**　This unofficial tool drives the desktop UI. Prompts, conversation history, source code and terminal output may be sent to Google. Keep secrets out of requests. Google determines quota usage. Only one generation can run at a time. Client updates can affect compatibility.

[Report a problem](https://github.com/Morton-Wu-PM/gemini-mac-cli/issues) with app versions and redacted diagnostics.
