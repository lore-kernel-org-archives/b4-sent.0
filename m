From: Erik Peterson <emcp@enser.io>
Subject: [PATCH 0/3] media: i2c: dw9807-vcm: Add DW9808 support and
 optional supplies
Date: Mon, 21 Dec 2026 07:48:44 +0000
Message-Id: <20261221-b4-dw9808-v1-0-515c0f1545ce@enser.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOSw4CIRAFrzLptR0Hog54FeOCTyu4YAygjplwd
 2mNy3qpVN4KhXKkAsdhhUzPWOKcOojNAC6YdCWMvjPIUR6EFArtDv1Lq1GhVkJOk98LrSR0/57
 pEpdv63T+cXnYG7nKATasKYQ2m+QCT4zbREvFf52lEEud85sftdY+Mjeb86EAAAA=
X-Change-ID: 20261218-b4-dw9808-981277d51982
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, linux-media@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839327; l=1680;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=jpktiUQcmRwZAYTtT6bLUViyGJ+ROcITi1z0zdKmYV0=;
 b=XU/TeUFJfU/eYMp0LQkgAvlZYV6NeeYwdQc2pumGM1akF7HcLrXD80JJptR1OibuAzZqLcszP
 WkXmuvklV7rCQyqiZNkmoXxrqh23T37IVJRmDW6+EmZvqTPYicjTumf
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Dongwoon DW9808 lens actuator in the rear cameras of the Samsung
Galaxy Tab S6 (SM8150) and Tab S7+ (SM8250) uses the DW9807 register
interface, plus a ring (SAC) drive mode that must be set up after every
power-up. On both tablets its supplies are switched and shared with the
camera sensor, and the driver never turns them on.

Patch 1 adds the compatible and the optional vdd and vio supplies to the
binding, patch 2 lets the driver manage those supplies through runtime
PM, and patch 3 adds the DW9808 ring-mode setup. Boards that describe
neither the supplies nor the new compatible see no change.

Tested on a Galaxy Tab S7+ with next-20261218 and this series: the lens
binds with the cameras on and stays runtime-suspended with no I2C
errors, focus_absolute values from 0 to 768 in steps of 128 read back,
and the part suspends again after close. Not run on next: moving the
lens against a target, system suspend, and a board without the
supplies. On a Galaxy Tab S6 with the same driver changes on a
downstream tree, a focus sweep moves the lens with a repeatable
contrast peak.

---
---
Erik Peterson (3):
      media: dt-bindings: dongwoon,dw9807-vcm: Add DW9808 and supplies
      media: i2c: dw9807-vcm: Add optional power supplies
      media: i2c: dw9807-vcm: Add DW9808 support

 .../bindings/media/i2c/dongwoon,dw9807-vcm.yaml    |  22 ++-
 drivers/media/i2c/dw9807-vcm.c                     | 194 ++++++++++++++++++++-
 2 files changed, 210 insertions(+), 6 deletions(-)
---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-dw9808-981277d51982

Best regards,
--  
Erik Peterson <emcp@enser.io>

