# Verification and recovery email

## Local development

Use `NODE_ENV=development` and `EMAIL_PROVIDER=local` in the ignored `backend/.env`. Start the API from `backend/`. Register a synthetic account in the app. In Finder open `backend/.local/outbox/` and inspect the newest JSON file privately in a text editor. Its name is the SHA-256 digest of the normalized email address. The fields are `purpose`, `code` and `expiresAt`. Enter the six digits in the app. A resend replaces that address's file. Remove local test mail when finished.

This sink stores plaintext codes with mode 0600 for manual testing. The runtime blocks it in staging and production. No email is sent. Automated tests use a memory-only capture. Never log, screenshot, commit or forward these files. Use development data only.

## Staging and production

1. Use separate Resend projects or scoped keys for staging and production. Verify a domain and complete its DNS checks using the [Resend domain guide](https://resend.com/docs/dashboard/domains/introduction).
2. Add `EMAIL_PROVIDER=resend`, a sender on that domain in `EMAIL_FROM`, and a sending key in the sealed Railway variable `RESEND_API_KEY`. Keep configuration on the API service.
3. Redeploy, then register one authorized test mailbox. Check delivery, verification, resend delay, recovery, password change, and revocation of old sessions. Use the provider's delivery dashboard to investigate failed messages without copying their content into application logs.

The [Resend send-email API](https://resend.com/docs/api-reference/emails/send-email) receives the sender, recipient, subject and plain text message over HTTPS. The API imposes an eight-second timeout. Blank provider configuration returns 503 for requests requiring delivery. A synchronous registration delivery failure also returns 503. Recovery and resend return the same acknowledgment for known and unknown addresses. Their asynchronous delivery can fail after acknowledgment, so retry after the cooldown. There is no persistent email job queue.

## Abuse and expiry controls

The server normalizes email case and whitespace. Gmail addresses use the ordinary email path. Each purpose has its own code, produced by a cryptographic random integer generator. Only an HMAC bound to user and purpose is persisted in PostgreSQL. Codes expire after ten minutes, allow five failed attempts, and can be replaced once per minute. Successful redemption consumes the code. Password reset and password change invalidate every session. Authentication routes additionally allow ten requests per IP per handler per minute per API replica. A single Railway replica is configured. Add a shared rate limiter before scaling horizontally.

## Verified email changes

From a signed-in device submit `POST /api/v1/users/me/change-email` with the target `email` and `currentPassword`. The server verifies the password and sends a code only to an available new address. Repeat that request after at least one minute to resend. Submit `POST /api/v1/users/me/verify-email-change` on the same device session with the same target `email` and six-digit `code`. The HMAC binds the owner, purpose, requesting session, normalized destination and code. The ten-minute and five-attempt limits also apply here.

Until confirmation the original identity remains in force. Successful confirmation keeps the permanent owner UUID, invalidates outstanding recovery codes, revokes all old sessions and issues a fresh session for the initiating device. Replace the Keychain credentials immediately. If the success response was interrupted, sign in with the new address and unchanged password. The audit event contains no email address or code.
