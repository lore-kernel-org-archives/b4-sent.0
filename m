From: Erik Peterson <emcp@enser.io>
Subject: [PATCH v2 0/4] media: i2c: dw9807-vcm: Add DW9808 support and
 power supplies
Date: Thu, 24 Dec 2026 03:29:04 +0000
Message-Id: <20261224-b4-dw9808-v2-0-bd526d8a1176@enser.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/02PwQ6CMAyGX4X0bJUuTIYn38NwYKPIPAyzIWII7
 +4GMfH4tX++9l8gsLcc4JIt4HmywQ4ugjhkYPrG3RltGxlELs4kSKEusH1XKldYKRJl2UqqlIC
 Yf3ru7Ly5bvXO4aUfbMYkSAndBEbtG2f6NEp4cjyPuNsFpVBvwzj4z/bRREkGv/Xf8YkwR0nS5
 B3JQhq+sotVjnaAel3XL0s4lf7YAAAA
X-Change-ID: 20261218-b4-dw9808-981277d51982
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, linux-media@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082947; l=3361;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=WTfJh6sLVnvBIMAHz19NEwo9EtGkSrj9nIeP73tQ2vI=;
 b=kAzqjlWl248/m7S2oefAlrJx+xGMguw++e1WmW7PAplcYPOQ+diH4VZxPMj/YXyZHcYxKitUR
 vGM/Y3QCxlhC9jXgXP4CHghtGmfSFCXov/z4n4w9OJnKkkyF3dUjpuc
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Dongwoon DW9808 lens actuator in the rear cameras of the Samsung
Galaxy Tab S6 (SM8150) and Tab S7+ (SM8250) uses the DW9807 register
interface. It also has a ring (SAC) drive mode, which the DW9807 register
map already describes (MODE 0x06, RESONANCE 0x07) but the driver never
set up. On both tablets the actuator's supplies are switched and shared
with the camera sensor, and the driver never turns them on.

Patch 1 adds the DW9808 compatible, with dongwoon,dw9807-vcm as its
fallback, and the vdd and vio supplies (required for the DW9808).
Patch 2 makes probe power the device up only when runtime PM will not
(an ACPI device in D0, or CONFIG_PM=n), as dw9768 does, and fixes remove
to match. Patch 3 lets the driver manage the supplies. Patch 4 adds the
DW9808 ring-mode setup.

Tested on a Galaxy Tab S7+ (next-20261218 kernel; this series' driver
loaded as a module):

 - The lens binds and stays runtime-suspended with both rails off; it
   powers up on open, focus_absolute 0 to 768 reads back, and it is
   suspended with the rails off again after close, 20 times in a row.
 - A focus sweep on the rear camera gives a single sharpness peak, 5.7
   times the minimum. Alternating between two focus positions gives the
   same 2.6x ratio four times in a row.
 - With the board's compatible reduced to the fallback alone, the driver
   uses the DW9807 sequence (no ring setup on the bus) and the lens still
   moves the same way: one peak, 5.5x.
 - s2idle with the lens suspended: no errors, the lens resumes suspended.

Not tested: a board without the supplies (the ACPI users of the
DW9807), and the DW9807 itself.

---
Changes in v2:
- Patch 1: dongwoon,dw9808 now falls back to dongwoon,dw9807-vcm. vdd
  and vio are required for the DW9808 and stay optional for the DW9807,
  whose users are ACPI. The ring-mode description is corrected. (Conor,
  Sashiko)
- Patch 2 is new: probe and remove follow the dw9768 pattern for
  CONFIG_PM=n and ACPI, remove unregisters the subdev before powering
  down, a focus write while suspended is only stored, and the PM ops use
  DEFINE_RUNTIME_DEV_PM_OPS() and pm_ptr(). (Sashiko)
- Patch 3: the supplies come from devm_regulator_get(), so there is no
  optional or vio-only corner, and a failed power-down write no longer
  fails runtime suspend. (Conor, Sashiko)
- Patch 4: DW9808 writes go through i2c_smbus_write_byte_data(), so a
  short write is an error. A failed ring setup powers the chip down
  before the supplies are cut. Probe runs the setup when it powers the
  device up. (Sashiko)
- Dropped the AI-assistance paragraph. (Conor)
- Link to v1: https://lore.kernel.org/r/20261221-b4-dw9808-v1-0-515c0f1545ce@enser.io

---
Erik Peterson (4):
      media: dt-bindings: dongwoon,dw9807-vcm: Add DW9808 and supplies
      media: i2c: dw9807-vcm: Power up in probe without runtime PM
      media: i2c: dw9807-vcm: Add power supplies
      media: i2c: dw9807-vcm: Add DW9808 support

 .../bindings/media/i2c/dongwoon,dw9807-vcm.yaml    |  35 ++-
 drivers/media/i2c/dw9807-vcm.c                     | 275 ++++++++++++++++-----
 2 files changed, 244 insertions(+), 66 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261218-b4-dw9808-981277d51982

Best regards,
--  
Erik Peterson <emcp@enser.io>

