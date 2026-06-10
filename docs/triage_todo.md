# Triage — Deferred L10N/RTL Tasks (Cycle 2)

These pages were out of scope for Cycle 1 (8-worker limit). Dispatch next cycle.

---

## Shared Widgets (HIGH PRIORITY — used by all pages)

- [ ] `presentation/widgets/gradient_header.dart` — Audit for hardcoded strings, directional padding (leading/trailing), back-arrow icon mirroring
- [ ] `presentation/widgets/field_box.dart` — Audit label/placeholder directionality, textAlign
- [ ] `presentation/widgets/app_card.dart` — Check for directional BorderRadius or padding
- [ ] `presentation/widgets/gradient_button.dart` — Check textAlign and padding
- [ ] `presentation/widgets/danger_button.dart` — Any hardcoded strings
- [ ] `presentation/widgets/otp_input_row.dart` — RTL input direction for OTP fields
- [ ] `presentation/widgets/status_badge.dart` — Hardcoded status strings (Confirmed, Pending, etc.)
- [ ] `presentation/widgets/specialty_chip.dart` — Any hardcoded strings
- [ ] `presentation/widgets/timeline_item.dart` — Event type labels, directional layout
- [ ] `presentation/widgets/outline_button_widget.dart` — Hardcoded strings or directional padding

---

## Feature Pages (unread — full audit needed)

- [ ] `presentation/pages/family/family_page.dart` — 'Family Members', 'Add New Member', 'Send Invitation', invite sheet
- [ ] `presentation/pages/family/family_member_detail_page.dart` — Member detail strings
- [ ] `presentation/pages/family/family_care_page.dart` — Family care strings
- [ ] `presentation/pages/notifications/notifications_page.dart` — 'Mark all as read', notification type labels
- [ ] `presentation/pages/lab/lab_results_page.dart` — Lab result labels, status strings
- [ ] `presentation/pages/medical_history/medical_history_page.dart` — Event type labels, timeline
- [ ] `presentation/pages/reports/reports_page.dart` — 'Upload New Report', report type labels
- [ ] `presentation/pages/summary/summary_page.dart` — Summary card strings
- [ ] `presentation/pages/pharmacy/pharmacy_order_page.dart` — Pharmacy listing, order strings
- [ ] `presentation/pages/profile/emergency_contacts_page.dart` — Page may be stub; audit
- [ ] `presentation/pages/profile/insurance_page.dart` — Page may be stub; audit

---

## Auth Sub-pages (partially read)

- [ ] `presentation/pages/auth/email_verification_page.dart` — Verification strings
- [ ] `presentation/pages/auth/forgot_password_page.dart` — Password reset strings
- [ ] `presentation/pages/auth/reset_password_page.dart` — New password strings
- [ ] `presentation/pages/splash/splash_page.dart` — Any text labels on splash

---

## Global RTL Issues (cross-cutting, requires own worker)

- [ ] `Icons.arrow_back_ios_new_rounded` used in `personal_info_page.dart` (L143) and potentially gradient_header — wrap with `Transform.scale(scaleX: Directionality.of(context)==TextDirection.rtl?-1:1)` since iOS-style back arrows do NOT auto-mirror
- [ ] `Icons.arrow_back_rounded` in `chatbot_page.dart` _ChatHeader (L207) — same mirror treatment
- [ ] `Text('›', ...)` chevrons in `profile_page.dart` (L289, L355) — replace with `Icon(Icons.chevron_right)` which auto-mirrors in RTL
- [ ] Audit all pages for `textAlign: TextAlign.right` or `TextAlign.left` that should be `TextAlign.start`/`TextAlign.end`
- [ ] Audit all pages for any remaining `Positioned(left:/right:)` → `PositionedDirectional`
- [ ] Audit all `BorderRadius.only(topLeft/bottomLeft/topRight/bottomRight)` that encode chat-bubble or card tails — flip per Directionality

---

## Post-Cycle-1 APK Build + Deploy

After Workers 1–8 complete and are merged:
1. `flutter gen-l10n` (if ARB files added) — N/A for this project, but run `flutter analyze`
2. `flutter build apk --release`
3. Copy to `releases/MediMe.apk`
4. SCP + deploy.sh
5. Install on MediMe_Pixel emulator and manually verify Arabic toggle on: home, schedule, medications, appointments, mfa, settings, chatbot

- [x] 044: seed 20-specialty doctor roster + Mon-Fri 09-17 availability backfill for all doctors; deploy to live db; verify specialty coverage = 20
