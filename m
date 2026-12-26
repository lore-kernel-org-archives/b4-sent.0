From: Nizat Mikayilli <nacht@dxdmail.cc>
Subject: [PATCH 0/2] media: i2c: Add SK Hynix Hi-1337 image sensor driver
Date: Sat, 26 Dec 2026 11:39:19 +0100
Message-Id: <20261226-hi1337-v1-0-0304832682ab@dxdmail.cc>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMz3YxMQ2Njc92URJMkc2MLgzQTy1QloOKCotS0zAqwQdGxtbUApFF
 h4VgAAAA=
X-Change-ID: 20261226-hi1337-da4b7380f49e
To: Nizat Mikayilli <nacht@dxdmail.cc>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>
Cc: Venkat Yadlapati <venkat.yadlapati@yahoo.com>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798281562; l=2068;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=lqa/ivYvcniP3a0ASPNLfFBD/0B62Z9IUOJ28465d5A=;
 b=e5mingvvAYyIeas2LwzY1soXkynq2lMnOP87U7HKQD0ZtLoEK0iyRzrQoQ4KH/5oLONToZgXx
 gV3gQy9Og4TBwLy7PejMC47fy66m7/lvxXuGAXOSnV7YRzR67HRFpgv
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This adds a driver for the SK Hynix Hi-1337, a 13 MP image sensor. The
Samsung Galaxy Tab S9 (SM-X710) uses it for its front and rear cameras.
The driver has one mode, 4000x3000 RAW10 at 30 fps.

The control registers are the same as in hi847.c and in the Hi-1336 driver
posted on 13 December [1], but the code loaded into the sensor and many
register values are different. hi847.c also only supports ACPI and has no
supplies and no reset GPIO, so I wrote a new driver. If you prefer one
driver for the Hi-1336 and the Hi-1337, please tell me.

The register values are from Samsung's GPL kernel source. I have no
datasheet and don't know the size of the full pixel array, so NATIVE_SIZE
is not reported. PIXEL_RATE is calculated from the link frequency.

Tested with the rear camera on next-20261221 plus three camera fixes from
the list. Colours, frame rate, exposure and gain are right, and it works
with libcamera. The picture is not sharp, nothing controls the lens yet.
The sensor passes v4l2-compliance, with two warnings because the crop is
fixed.

Unbinding the driver gives a clock warning on SM8550, because the power
domain of the camera clock is already off then.

The device tree change for the tablet will be sent separately.

[1] https://lore.kernel.org/r/20261213-aries-camera-v1-4-88d84cb310dc@yahoo.com

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>

---
Nizat Mikayilli (2):
      dt-bindings: media: i2c: Add SK Hynix Hi-1337
      media: i2c: Add SK Hynix Hi-1337 image sensor driver

 .../bindings/media/i2c/hynix,hi1337.yaml           | 100 +++
 MAINTAINERS                                        |   6 +
 drivers/media/i2c/Kconfig                          |  10 +
 drivers/media/i2c/Makefile                         |   1 +
 drivers/media/i2c/hi1337.c                         | 963 +++++++++++++++++++++
 5 files changed, 1080 insertions(+)
---
base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
change-id: 20261226-hi1337-da4b7380f49e

Best regards,
-- 
Nizat Mikayilli <nacht@dxdmail.cc>

