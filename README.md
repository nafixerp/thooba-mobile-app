# NAFO — Gold Scheme Customer & Agent App

Flutter app for the Scheme ERP backend at `E:\xampp\htdocs\schemeerp`.
One build serves both audiences: **customers** save into gold schemes and pay
installments, **agents** manage their book and collect in the field.

---

## Quick start

```bash
# from E:\xampp\htdocs\NAFO
E:\flutter\bin\flutter pub get
E:\flutter\bin\flutter run            # pick a device when prompted
```

Make sure Apache and MySQL are running in XAMPP first.

### Pointing the app at your server

The API address is **not compiled in**, but there is no settings button on the
landing screen. To change it, **long-press the shop logo** (top-left) — that
opens Server Settings. After login it is also under Profile → Server settings.
Type the address, press **Test**, then **Save**; `/api/v1` is appended for you.

The landing screen itself is driven entirely by the admin panel: banners, the
offer posters, the jewellery strip and the About text all come from the
database, with Login and Register pinned underneath.

| Where you run the app | Address to use |
|---|---|
| Android emulator | `http://10.0.2.2:8080/schemeerp` *(the default)* |
| Chrome / desktop on this PC | `http://localhost:8080/schemeerp` |
| Real phone on the same WiFi | `http://<your-PC-IP>:8080/schemeerp` |

For a real phone, run `ipconfig`, take the IPv4 address, and allow port 8080
through Windows Firewall. The phone and the PC must be on the same network.

---

## Logging in

There is **one Login button** on the landing screen — no separate agent button.
The single identifier field decides who you are:

| What you type | What the form becomes |
|---|---|
| 10-digit mobile number | Customer — Password / OTP toggle, Forgot password, Register |
| Anything with a letter (`AGT00001`, a username) | Agent — password only |

Typing an agent code flips the screen into agent mode: the icon changes, a
banner reads "Agent login — enter the password issued by the office", and the
OTP toggle and registration links disappear. Agent login is therefore never
advertised to customers, but is always one field away for staff.

### Customer

- **Password** — mobile number + password.
  A brand new account's password *is the mobile number*; the app then forces a
  change before letting them in.
- **OTP** — mobile number, then the code sent by SMS.

Registration is self-service (**Register** on the landing screen) and is
OTP-verified. "Forgot password" is also OTP-verified.

While `OTP_EXPOSE=true` in the server `.env`, the API returns the OTP in its
response and the app prefills it, so you can test without an SMS provider.
The code is also written to `storage/logs/laravel.log`.
**Turn `OTP_EXPOSE` off before going live.**

### Agent

Agents do **not** self register. The office creates them, and they sign in with
their username / agent code / phone / email plus their password. Seeded demo
agent: `AGT00001` / `agent@123`.

An agent created without a password can sign in once with their phone number,
and is then forced to set a real one.

## Branding

The app takes its name from the admin panel, not from the build. `Settings →
company_name` and `company_tagline` are served by `/api/v1/app-config` and used
for the landing header, the login screen and the profile footer — so renaming
the shop needs no new APK. `company_phone` becomes "Contact support".

---

## What each side can do

**Customer** — landing posters and live gold rates before login · the jewellery
catalogue (browsable without an account, filtered by category) · browse and
join a scheme (choosing the installment amount) · see every scheme with its
progress, schedule and payments · pay · payment history with approval status ·
passbook (ledger statement) · reward points, redeem and referral code · profile
and password.

The **Jewellery** tab reads `/api/v1/products`; items you add under admin
*Masters → Products* show up with their photo, weight and price. With no
products listed the tab shows the categories and an empty state.

**Agent** — dashboard (today's / this month's collection, due and overdue
counts, pending commission) · customer book with search · register a walk-in
customer · enrol a customer in a scheme · record a field collection with proof ·
due list with call and collect actions · full collection history · commission
statement and payout history.

---

## Payments

Two routes, both reachable from the Pay screen:

1. **Online (Razorpay).** The server creates the order, the app opens the
   checkout, and the server verifies the HMAC signature before the money is
   booked. Available on Android and iOS.
2. **UPI / GPay or bank transfer.** The screen shows your UPI ID, QR and bank
   details, can launch a UPI app with the amount prefilled, and takes the
   **payment screenshot plus the reference number**. It is submitted as
   `PENDING` for the office to approve.

Online payment appears **only** when `RAZORPAY_KEY_ID` and
`RAZORPAY_KEY_SECRET` are set in the server `.env`. With them blank the app
silently falls back to the manual routes — nothing breaks. Razorpay has no web
implementation, so the web build always uses the manual routes.

To enable it:

```env
RAZORPAY_KEY_ID=rzp_test_xxxxxxxx
RAZORPAY_KEY_SECRET=xxxxxxxxxxxxxxxx
RAZORPAY_WEBHOOK_SECRET=xxxxxxxx     # optional but recommended
```

Point the Razorpay webhook at `POST {APP_URL}/api/v1/payment/webhook` so a
payment still gets booked if the app is killed mid-checkout.

---

## Project layout

```
lib/
  core/         api_client.dart (HTTP + error handling), prefs, theme, formatting
  models/       models.dart — every API payload, defensively parsed
  services/     api_service.dart — one typed method per endpoint
  state/        session.dart — who is signed in; drives the root router
  widgets/      shared UI (empty/error states, status chips, stat tiles)
  screens/
    landing_screen.dart          posters + login options (pre-login)
    settings/                    server address
    auth/                        customer login, OTP, register, reset, change
    customer/                    shell, home, schemes, payments, passbook, points, profile
    agent/                       shell, dashboard, customers, due list, collect, commission
```

`main.dart` routes on session state: splash → landing → *forced password
change* → customer or agent shell.

---

## Tests

```bash
E:\flutter\bin\flutter test        # 29 tests: URL handling, error parsing, model parsing
E:\flutter\bin\flutter analyze     # clean
```

## Builds

```bash
E:\flutter\bin\flutter build apk --release      # Android
E:\flutter\bin\flutter build web                # web (manual payment only)
E:\flutter\bin\flutter build ios --release      # needs macOS
```

Android and web are verified building on this machine. iOS is configured
(permissions, UPI query schemes, deployment target 13.0) but can only be
compiled on macOS.

---

## Before you go live

- [ ] `OTP_EXPOSE=false` — stop returning the OTP in API responses.
- [ ] Set `SMS_DRIVER=msg91` (or `twilio`) with real credentials. Until then
      OTPs only reach `storage/logs/laravel.log`.
- [ ] Add the Razorpay **live** keys, and the webhook secret.
- [ ] Serve the API over HTTPS, then remove the cleartext exceptions:
      `android/app/src/main/res/xml/network_security_config.xml` and the
      `NSAppTransportSecurity` block in `ios/Runner/Info.plist`.
      Apple rejects a blanket arbitrary-loads exception without justification.
- [ ] Replace the debug signing config in `android/app/build.gradle.kts` with
      your own upload keystore.
- [ ] `APP_DEBUG=false` on the server.
- [ ] Replace the launcher icon and the placeholder splash.
