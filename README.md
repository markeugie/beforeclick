# BeforeClick

A Flutter and iOS app that lets you inspect suspicious links before opening them — via paste, QR code scanning, or the iOS Share Sheet.

## How It Works (Technical Details)

### Local / On-Device Checks
- **URL Parsing (`dart:core` `Uri`)**: Parses scheme, `userInfo`, raw IPv4/IPv6 hosts, Punycode (`xn--`) domains, subdomain depth, and high-risk TLDs.
- **Brand Impersonation & Lookalikes**: Runs leetspeak normalization and Levenshtein distance checks against protected global and Australian brands.
- **Open Redirects & Tracking Cleanup**: Inspects query-parameter redirect targets and strips common tracking parameters so you can copy a clean URL.
- **Redirect Resolution (`package:http`)**: Resolves shortened links using `HEAD` (falling back to `GET` on `405`/`501`) with `followRedirects: false`, capped at 5 hops within a 4-second timeout.
- **TLS Certificate Inspection (`SecureSocket.connect`)**: Verifies HTTPS certificate validity and expiry without loading the page body.

### Optional Online Safety Check
When **Online Safety Check** is switched on, BeforeClick additionally queries:
- **Google Web Risk API**: Checks for known phishing, malware, and social engineering threats.
- **URLhaus**: Checks for URLs distributing malicious downloads.
- **RDAP (`rdap.org`)**: Checks domain registration age (flagging newly registered domains).

### Source & Packages
- URL Validator: `lib/services/domain_validator.dart`
- `dart:core` (`Uri` class)
- `package:http`

*Independent app built with the help of Gemini AI assistant.*
