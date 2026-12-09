From: Nick Dowsett <nick42d@gmail.com>
Subject: [PATCH v2 0/4] platform/x86: clevo-laptop: add initial Rust driver
 for keyboard backlight
Date: Wed, 09 Dec 2026 17:58:18 +0800
Message-Id: <20261209-clevo-laptop-v2-0-dfb810482782@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/1WOQQ6DIBREr2L+ujRArJKueg/jQuGrv1EhoKSN8
 e5Fmy66mrzFm5kNAnrCAPdsAz00c4+MTCKQXBZCSM70iNGysXGLdUyU3BQ3pU1RKrhkMFBYrH+
 fehQpqp8o/8UoGGdKCYNtl5u85Y9+ami8ajtBvacm57Gj1/mkqr8c1vaJejneHFseIwWyc2K57
 x/KjJqmugAAAA==
X-Change-ID: 20261120-clevo-laptop-170d658cd678
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Nick Dowsett <nick42d@gmail.com>, Miguel Ojeda <ojeda@kernel.org>, 
 Boqun Feng <boqun@kernel.org>, Gary Guo <gary@garyguo.net>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Alice Ryhl <aliceryhl@google.com>, Trevor Gross <tmgross@umich.edu>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>
Cc: Armin Wolf <W_Armin@gmx.de>, Werner Sembach <wse@tuxedocomputers.com>, 
 linux-kernel@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 rust-for-linux@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796810413; l=2589;
 i=nick42d@gmail.com; s=20261127; h=from:subject:message-id;
 bh=wg3wtudkbLsjyuJwLVw2Q7NZPyWSDEwfI7Siln1nXh4=;
 b=PFz03rHbEfAkzyGL0oWBJgJMXP9Lt0KC56/58jIOabumfkSrBj20RY8/NCehzGveogGMHqftd
 VKpYaiAmbavAIqJw35vuMewcKPoHG6wLV00Z71DlhXU/0tUqObxH5pQ
X-Developer-Key: i=nick42d@gmail.com; a=ed25519;
 pk=rewGRrQm8GTjt8ii+wLiI2tUWP5gtTF4pntVEMNXrj8=
X-Endpoint-Received: by B4 Relay for nick42d@gmail.com/20261127 with auth_id=1660
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds a new Rust platform driver MVP (`clevo-laptop`) for
Clevo barebones laptops (e.g Metabox, TUXEDO, Sager, XMG), starting with
5-step white keyboard backlight control on the NL57AU board.

It is intended as the first in-tree user of the Rust WMI abstractions,
and a starting point to be extended to additional Clevo models and EC
features.

What's included:
- Type-safe EC WMI query interface.
- Probe, gate on supported boards, and driver registration.
- Backlight type detection following tuxedo-drivers rules, and LED
  classdev registration.

Dependencies (not yet merged):
- Rust LED classdev abstractions (Markus Probst):
  https://lore.kernel.org/all/20261203-rust_leds-v29-0-dc8a8ccb96d7@posteo.de/
- Rust WMI abstractions (change-id: 20261119-rust-wmi-c6b0e0fe97a7):
  https://lore.kernel.org/all/20261208-rust-wmi-v3-0-d9a4439612ed@gmail.com/
- Rust DMI abstractions (change-id: 20261121-rust-dmi-c49d2041d7e2):
  https://lore.kernel.org/all/20261128-rust-dmi-v3-1-3905388166a4@gmail.com/

Tested on a Clevo/Metabox NL57AU laptop.

Changes in v2:
- Clean up some wording in Kconfig around target devices and use all-caps
  for TUXEDO (Werner Sembach).
- Simplify commit messages and remove bullet lists (Ilpo Järvinen).
- Reject invalid responses in GetBiosFeatures2 (Sashiko).
- Fix ambiguous associated type error in the kernel test robot build.
- Fix LEDS_CLASS dependency - should be Y for a Rust driver.
- Move last `pr_debug!` over to `dev_dbg!`.
- Remove exploratory EC call - shouldn't be required since we gate on
  board name prior to this.
- Add check for current keyboard backlight brightness on probe, instead
  of setting to 0 every time.
- Small refactors and tidy ups.
- Rebase onto `v7.4-rc6` and update dependencies.

---
Nick Dowsett (4):
      platform/x86: clevo-laptop: add minimal WMI driver skeleton
      platform/x86: clevo-laptop: add EC WMI query interface and BIOS feature check
      platform/x86: clevo-laptop: probe keyboard backlight type and detect 5-step white backlight
      platform/x86: clevo-laptop: register 5-step white keyboard backlight LED device

 MAINTAINERS                          |   6 +
 drivers/platform/x86/Kconfig         |  16 ++
 drivers/platform/x86/Makefile        |   3 +
 drivers/platform/x86/clevo-laptop.rs | 416 +++++++++++++++++++++++++++++++++++
 4 files changed, 441 insertions(+)
---
base-commit: 7ef596b375eef05a3491a2451fee6d91527ed6e2
change-id: 20261120-clevo-laptop-170d658cd678

Best regards,
--  
Nick Dowsett <nick42d@gmail.com>

