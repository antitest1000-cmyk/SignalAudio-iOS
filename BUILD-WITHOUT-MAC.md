# Build and install Signal Audio without a Mac

This source project includes GitHub Actions configuration at `.github/workflows/build-ios.yml`. It compiles for an actual arm64 iPhone, packs the app into an **unsigned IPA**, checks the app bundle and ZIP integrity, and uploads the IPA as a downloadable artifact.

## 1. Build using GitHub

1. Sign into [GitHub](https://github.com).
2. Create a repository at [github.com/new](https://github.com/new). A private repository keeps the source private; a public repository makes the code and build output publicly visible. Do not put private API keys or signing credentials in either repository.
3. Extract the downloaded **SignalAudio-GitHub.zip**. Upload the extracted files and folders (including `.github`, `SignalAudio.xcodeproj`, `SignalAudio` and `SignalAudioTests`) **directly into the repository root**. Do not upload the ZIP or a wrapper folder. For a new repository, the initial upload to `main` triggers a build; use the manual action if it has not run.
4. In the repository, open **Actions → Build iPhone IPA → Run workflow → Run workflow**. If this option is missing, verify that the workflow file is in `.github/workflows/` on the default branch and Actions is enabled.
5. Wait for the workflow to become green. Open the successful run and download the artifact named **SignalAudio-unsigned-IPA**. GitHub downloads an artifact ZIP. Extract it to obtain `SignalAudio.ipa`.

No Apple credentials or paid developer membership are required for this **build**. Standard GitHub-hosted runners are free for public repositories and use the account's included allowance in private repositories: [GitHub Actions billing](https://docs.github.com/en/actions/concepts/billing-and-usage). Check your account's usage and budget before running jobs if the repository is private.

## 2. Sideload on an iPhone using Windows

The build output is deliberately unsigned. It is not directly installable by tapping the IPA.

1. On your Windows PC, install [Sideloadly](https://sideloadly.io/) from its official site.
2. Follow its official Windows setup instructions for any Apple drivers/software prerequisites.
3. Connect your iPhone to the PC and trust the computer if prompted.
4. Open Sideloadly, select your device and drag in `SignalAudio.ipa`.
5. Sign using your own Apple ID in Sideloadly. Never share passwords or account codes in chat. Follow the prompts.
6. On iOS, enable Developer Mode if the system requires it, and verify your developer app under Settings if prompted.

With free Apple ID signing, the app usually needs to be signed again after seven days. Only install an IPA from your own repository/build you trust. If you do not have a Windows PC or another compatible signing computer, this workflow can produce an IPA but does not itself provide a free way to install it on your phone.

## Build status

Configured and checked for valid workflow YAML, correct project references, and file packaging. The GitHub build has **not yet been run or confirmed successful**. The first Actions run must actually compile the source against the iOS SDK. If it fails, share the relevant build log for debugging.

The app includes a local player and official YouTube catalog/handoff, not unauthorized audio extraction or ad bypass.
