From: Nick Dowsett <nick42d@gmail.com>
Subject: [PATCH v3 0/5] rust: wmi: add ACPI WMI bus abstractions
Date: Tue, 08 Dec 2026 18:13:38 +0800
Message-Id: <20261208-rust-wmi-v3-0-d9a4439612ed@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/02N0Q6CIBhGX8VxHQ2wML3qPVoXgD/6t9QGSjXnu
 wfWlpdn+875ZuLBIXhSZTNxENDj0EfIdxkxreoboFhHJoIJyTkvqZv8SJ8dUiM1A2ahLFRB4vz
 hwOJrTV2uX/aTvoEZk58WLfpxcO/1K/C0+2WF+GcDp4zKPH7VJZzEwZybTuF9b4aOpGwQW7HYi
 CKKR22VVbqWSsJWXJblA7sC/eXrAAAA
X-Change-ID: 20261119-rust-wmi-c6b0e0fe97a7
To: Armin Wolf <W_Armin@gmx.de>, Miguel Ojeda <ojeda@kernel.org>, 
 Boqun Feng <boqun@kernel.org>, Gary Guo <gary@garyguo.net>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Alice Ryhl <aliceryhl@google.com>, Trevor Gross <tmgross@umich.edu>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>
Cc: platform-driver-x86@vger.kernel.org, rust-for-linux@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Nick Dowsett <nick42d@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796724886; l=3318;
 i=nick42d@gmail.com; s=20261127; h=from:subject:message-id;
 bh=QMRpJGD5pNNaKByD8Z0yL662SzCpgxxzgbYNkC5+gDo=;
 b=xubF17RSrfCrC9xdSELkztzTj20Ep8XFyxUYIMudZOIXDzhd8koFX5nkncUbqI09C+Meiet5c
 vs7iCpuxcxAAY5xxVQooOG8xqF4JB+EH3DlEbDNf0gwc10RI7ltrcx5
X-Developer-Key: i=nick42d@gmail.com; a=ed25519;
 pk=rewGRrQm8GTjt8ii+wLiI2tUWP5gtTF4pntVEMNXrj8=
X-Endpoint-Received: by B4 Relay for nick42d@gmail.com/20261127 with auth_id=1660
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is the latest update to the buffer-API based WMI bus Rust
abstractions series.

This is the bare minimum functionality needed to support an in-tree user,
a Clevo laptop keyboard backlight driver [1] (note, the driver has two
other dependencies).

[1] https://lore.kernel.org/all/20261122-clevo-laptop-v1-0-881debf4d4b0@gmail.com/

What's covered is driver probe, registration and unregistration, device
id table, and a safe implementation of `wmidev_invoke_method` that
returns an owned RAII buffer.

Open question for R4L reviewers:
The C subsystem essentially implements it's own KBox<[u8]> which I have
wrapped in an RAII guard (`wmi::Buffer`) in patch 5. From what I can
see, it can be a bit of a safety minefield to construct a regular Box
from a C type (see
https://doc.rust-lang.org/std/boxed/index.html#memory-layout).
However, it would make the API a little nicer to use KBox instead so
would be keen to get your thoughts on whether this is sound. Myself and
Armin were comfortable with the Buffer type otherwise.

---
Changes in v3:
- Set probe_type to `PROBE_PREFER_ASYNCHRONOUS` (Armin Wolf).
- Remove redundant check for length 0 in buffer deref, and document
  invariant in C core (Armin Wolf).
- Make commit messages more concise, based on feedback from Ilpo on my
  driver submission.
- Added usage notes for Driver trait.
- Rebased onto v7.4-rc6.
- Link to v2: https://patch.msgid.link/20261127-rust-wmi-v2-0-5bfafabd6a6e@gmail.com

Changes in v2:
- Add inline annotations (Sashiko)
- Add / standardise `// INVARIANT:` documentation (Sashiko).
- Additional comments documenting device construction state, expand
  abbreviation in module documentation, and fix typos.
- Rebased onto v7.4-rc4.
- Link to v1: https://patch.msgid.link/20261122-rust-wmi-v1-0-63111d9e824c@gmail.com

To: Armin Wolf <W_Armin@gmx.de>
To: Miguel Ojeda <ojeda@kernel.org>
To: Boqun Feng <boqun@kernel.org>
To: Gary Guo <gary@garyguo.net>
To: Björn Roy Baron <bjorn3_gh@protonmail.com>
To: Benno Lossin <lossin@kernel.org>
To: Andreas Hindborg <a.hindborg@kernel.org>
To: Alice Ryhl <aliceryhl@google.com>
To: Trevor Gross <tmgross@umich.edu>
To: Danilo Krummrich <dakr@kernel.org>
To: Daniel Almeida <daniel.almeida@collabora.com>
To: Tamir Duberstein <tamird@kernel.org>
To: Alexandre Courbot <acourbot@nvidia.com>
To: Onur Özkan <work@onurozkan.dev>
Cc: platform-driver-x86@vger.kernel.org
Cc: rust-for-linux@vger.kernel.org
Cc: linux-kernel@vger.kernel.org

---
Nick Dowsett (5):
      platform/wmi: document ZERO_SIZE_PTR for empty output buffers
      rust: wmi: add basic WMI device abstraction
      rust: wmi: add DeviceId and wmi_device_table! macro
      rust: wmi: add Driver trait, Adapter and implement RegistrationOps
      rust: wmi: add Buffer and Device::invoke_method()

 MAINTAINERS                     |   1 +
 drivers/platform/wmi/core.c     |  11 +-
 rust/bindings/bindings_helper.h |   1 +
 rust/kernel/lib.rs              |   2 +
 rust/kernel/wmi.rs              | 387 ++++++++++++++++++++++++++++++++++++++++
 5 files changed, 398 insertions(+), 4 deletions(-)
---
base-commit: 6d79e18b09bfd3875bfba4d8988f939e1fa6751e
change-id: 20261119-rust-wmi-c6b0e0fe97a7

Best regards,
--  
Nick Dowsett <nick42d@gmail.com>

