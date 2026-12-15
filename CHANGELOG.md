# Changelog

## v1.0.0 (2026-12-15)

First stable release. Includes everything from the 1.0.0 release candidates, plus:

### Fixed

* Swoosh adapter no longer sends `"content_id": null` for regular (non-inline) attachments,
  which Resend rejected with a 422 validation error. `Resend.Emails.Attachment` now omits
  `nil` fields when encoded to JSON (#14, #16).
* `Resend.Emails.Attachment` no longer sends an empty `"path": ""`; `:path` now defaults to `nil`.

### Added

* Swoosh adapter supports Resend-specific fields via `Swoosh.Email.put_provider_option/3`:
  `:template`, `:tags`, `:scheduled_at` and `:topic_id` (#12, #13).
* Apache 2.0 `LICENSE` file (#11).
* `:req_options` is documented and included in the `t:Resend.config/0` type.

### Changed

* Relaxed the Req requirement to `~> 0.5 or ~> 0.6 or ~> 0.7`, so apps on newer Req can install it.

## v1.0.0-rc.0 – v1.0.0-rc.3

### Breaking changes (from 0.4.x)

* Replaced Tesla and Hackney with [Req](https://github.com/wojtekmach/req). `Resend.Client.TeslaClient`
  is removed and `Resend.Client.ReqClient` is the default client. Custom clients still implement
  the `c:Resend.Client.request/2` callback.
* Removed the deprecated `audience_id` from contacts, segments and topics in favor of segments.
* `Resend.ApiKeys.remove/2` returns `Resend.Empty` instead of an `ApiKey` struct.

### Added

* Full Resend API coverage: `Resend.Audiences`, `Resend.Broadcasts`, `Resend.Contacts`,
  `Resend.ContactProperties`, `Resend.ReceivedEmails`, `Resend.Segments`, `Resend.Templates`,
  `Resend.Topics` and `Resend.Webhooks`.
* `Resend.Emails`: `send_batch/2`, `list/1`, `update/3`, `cancel/2`, `list_attachments/2`,
  `get_attachment/3`, and `:template`, `:tags`, `:scheduled_at` and `:topic_id` options on `send/2`.
* `Resend.Domains.update/3`.
* Per-client `:req_options`, merged into every request.
* Integration test suite against the live Resend API (`mix test --include integration`).

## v0.4.5 and earlier

See the [GitHub history](https://github.com/elixir-saas/resend-elixir/commits/v0.4.5).
