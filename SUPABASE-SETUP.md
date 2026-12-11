# Supabase setup for CampusShield II

## 1. Create a project

Create a new project in the Supabase dashboard and wait for it to finish provisioning. Open **SQL Editor**, start a new query, paste the entire contents of `supabase/schema.sql`, and run it once. The script creates the examination table, row-level security policies, and a submission lock. It is intended for a new project; do not run it repeatedly on an existing table.

## 2. Connect the application

In the project dashboard, open **Connect** and copy the Project URL and publishable API key. In the application folder, copy `.env.example` to `.env.local` and replace the placeholders:

```text
VITE_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
```

Use the publishable key, never a secret or service-role key. Restart the development server after changing the file. The publishable key is included in the browser application; the database policies protect student records.

## 3. Create student accounts

In **Authentication > Users**, create an email/password user for each student. Confirm the email in the dashboard when creating the account if that option is available, or complete the email confirmation flow. Give each student their own credentials securely. The app signs in existing users; it does not provide public registration. For a controlled exam, disable public sign-ups in the project's Authentication settings. Assign the set separately and tell each student which set to select.

## 4. Run and check

```powershell
npm.cmd install
npm.cmd run dev
```

Sign in with a test student account, fill in the candidate details, and use **Save draft**. Sign out and sign back in to verify the draft loads. Complete all fields and actions, submit, and verify the locked screen appears. Test with a second account and verify it cannot see the first student's work. Review the rows in **Table Editor > exam_attempts** as the project administrator; `exam_data` contains the student details, answers, and actions, and `status` and `submitted_at` indicate submission. Students should also export the TXT and JSON and capture screenshots as requested by the exam paper.

## Important operating notes

- A student must press Save draft to sync current changes; browser-local changes are not automatically uploaded. Submission saves the current state. A failed save is reported on screen.
- There is one attempt per account. Submission is locked by the database; it is not a timed exam, proctoring tool, grading system, or tamper-proof exam. The instructor selects sets outside the application; students can change their own set before submission.
- Answers, simulated evidence and UI code are available in the browser. This is not suitable for keeping exam scenarios secret from a technically capable student. The database does not guarantee the completeness or truth of client-supplied responses.
- The application currently runs on the machine where `npm run dev` is started and listens only on localhost. Other students need their own copy and configuration, or the instructor must arrange deployment and access. An instructor should test the exact deployment, network, accounts, and Supabase policies before the exam.
- Browser-local drafts and Supabase sessions remain on a shared computer until cleared or signed out. Use separate accounts and sign out between students. Back up the database according to your institution's requirements. Do not use real institutional or student confidential data as simulated evidence.

## Instructor dashboard

The instructor dashboard uses the database-managed admin list and the functions in `supabase/admin.sql`. Run that script in the Supabase SQL Editor after creating the administrator account and after `schema.sql`; the script grants access to the account named in it. Only administrators can load submitted attempts. The dashboard exports an Excel-compatible CSV containing questions, responses and applied actions. Keep account credentials and exports private.

## Fullscreen interruption deductions

After `admin.sql`, run `supabase/interruption-penalty.sql` in the SQL Editor. Each recorded interruption deducts 3 points from the instructor-entered total, with a minimum final score of zero. Fullscreen and tab visibility are browser signals, which can be interrupted by operating-system prompts and cannot guarantee detection of every activity; instructors should review circumstances before relying on deductions. Browsers require the student to click to re-enter fullscreen.

To enable admin deletion, run `supabase/delete-submission.sql` after `admin.sql` and `interruption-penalty.sql`. Confirmed deletion removes the submitted attempt, its interruption deductions, and any saved scores, while preserving the student account. Browser-local drafts are reset when the student next loads the app.

Run `supabase/search-submissions.sql` after `admin.sql` to enable the admin candidate name search. Searches match any part of a name without case sensitivity; CSV export contains the currently matching results.

Run `supabase/in-progress.sql` after the admin, interruption, and delete scripts. The In progress tab lists started, unsubmitted exams and refreshes every 15 seconds. The time is first recorded when the student accepts the start warning; it does not indicate whether the student is currently online.
