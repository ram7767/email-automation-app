# EmailAutomation — User Guide

> NOTE: If a referenced file path no longer exists, refresh this doc.

A walkthrough for end users (job seekers). Assumes no prior Chrome-extension experience.

## 1. Install the mobile app

**Android (sideload):**
1. Open the project's [GitHub Releases](../../releases) on your phone
2. Download the APK matching your device — usually `app-arm64-v8a-release.apk` (most modern phones)
3. Settings → enable "Install from unknown sources" for your file manager
4. Tap the APK → Install

**Play Store:** invite-only internal track during MVP. Public release post-MVP.

## 2. Sign in

Tap **Sign in with Google**. Google asks for three things:

| Permission | Why we need it |
|---|---|
| Google account identity (email, profile) | Show your name in the app |
| **Google Drive — see/edit files this app creates** (`drive.file`) | Store your profiles, resumes, templates, and send history. We never see other Drive files. |
| **Send email on your behalf** (`gmail.send`) | Send job applications. We cannot read or delete email. |

After consent, the app creates an `EmailAutomation/` folder in your Drive — that is your data.

## 3. First-run setup

1. **Profiles** tab → **+ Profile** → name your tech stack (e.g., "Flutter", "React")
2. Open the profile → **+ Category** → name the role (e.g., "Senior Developer", "Tech Lead")
3. You are ready to add a resume and template

## 4. Upload your first resume

1. Open a category → **Resumes** → **+ Upload**
2. File picker opens. Supported: **PDF, DOCX, DOC** (PDF recommended)
3. The file uploads to your Drive folder. Re-uploads create a new version; old versions stay in Drive trash for 30 days.

## 5. Write your email template

1. Open a category → **Email template** → edit inline
2. Use placeholders. They get replaced at send time:
   - `{{recipientName}}` — from the LinkedIn/Indeed profile you're viewing
   - `{{role}}` — job title from the page
   - `{{company}}` — company name from the page
3. Tap **Preview** to see interpolation against a fake recruiter
4. Save. The template is `email_template.md` inside the category folder.

## 6. Install the browser extension

1. On your laptop, open the [extension repo's Releases](../../../email-automation-extension/releases)
2. Download `email-automation-extension-vX.Y.Z.zip` and unzip
3. Open `chrome://extensions` → toggle **Developer mode** (top-right)
4. Click **Load unpacked** → choose the unzipped folder
5. Pin the extension from the puzzle-piece menu
6. Click the extension icon → **Sign in with Google** (same account as the mobile app)

## 7. Send your first application from LinkedIn

1. Open a recruiter's LinkedIn profile (or an Indeed job posting)
2. A floating **Send via EmailAutomation** button appears bottom-right
3. Click it → 3-step modal:
   - **Step 1:** pick profile (e.g., "Flutter")
   - **Step 2:** pick category + resume
   - **Step 3:** preview the interpolated email → **Send**
4. Toast confirms send. The send is also logged to your Drive.

## 8. Review what you've sent

Open the mobile app:
- **Dashboard** tab — totals (today, last 7 days), grouped by profile and category
- **History** tab — chronological list, search by recipient/company, filter by date range

The extension intentionally does not show history. The mobile app is the single review surface.

## 9. Troubleshooting

| Problem | Try this |
|---|---|
| "Sign-in failed" on first launch | Check the OAuth client_id is configured for your Android package + SHA-1. See `docs/DEVELOPER_GUIDE.md`. |
| Drive folder missing after sign-in | Pull-to-refresh on Profiles tab — triggers `DriveClient.ensureRoot()` |
| Send queue stuck (extension shows "Pending") | Click the extension icon → **Force refresh queue**. Check Gmail quota in Google Cloud Console. |
| App shows old data | Pull-to-refresh on Dashboard, or sign out + back in to invalidate caches |
| Resume upload fails | File > 25 MB is rejected by Drive's `media` upload path — keep resumes < 5 MB |

## 10. Sign out / delete your data

- **Sign out** (Settings) clears the local token. Drive data is preserved.
- **Delete all data** — manually delete the `EmailAutomation/` folder in [drive.google.com](https://drive.google.com) → empty Trash.

---
_Last reviewed: 2026-05-16_
