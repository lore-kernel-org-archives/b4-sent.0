From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH v3 0/4] media: i2c: ov7251: software reset settle,
 autosuspend, and non-continuous clock
Date: Mon, 30 Nov 2026 21:10:32 +0100
Message-Id: <20261130-ov7251-strobe-ncont-v3-0-cc706dd0e716@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw7CIBQFf6VhLQZuX+jK/zAuCt62GAsGkGia/
 rtQN10Yl5OcMzMTj06jJ8diJg6j9tqaBOWuIGrszIBUXxMTYNBwDi21sYWaUx+clUiNsiZQLgR
 UXNZ1KZGk58Nhr1+r9Xz5sn/KG6qQVXkxah+se6/ZyPPufyFyyqjCvhOqUQyYPA1Tp+97ZSeSC
 xG2DvHbAclxqEBIKZuyanHrWJblAyQyqiUMAQAA
X-Change-ID: 20261127-ov7251-strobe-ncont-188241b553be
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jacopo Mondi <jacopo@jmondi.org>, 
 Todor Tomov <todor.too@gmail.com>, Daniel Scally <djrscally@gmail.com>, 
 Andy Shevchenko <andriy.shevchenko@linux.intel.com>
Cc: Antoine Pichot <antoine.pichot@gmail.com>, 
 Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>, 
 Mauro Carvalho Chehab <mchehab+samsung@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796069435; l=3326;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=UUisDJGggaLfrMHQw3kjDm4i+x+6DHjav/tyIDMfb/w=;
 b=UQaukK4A7a8DYztZ77zBVbakMbkL4jxj4DRn/8b8A3nx9d5b4zzWtNaSykJtXuagaGr9TVMho
 YXIjadXBNdLDR3yFWJy5SBtKK0tiSJCAEQbQ/yckaeg/in16OMc7A4U
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds four small fixes and Qualcomm SC8180X enablement
changes for the OmniVision OV7251 sensor binding and driver, rebased on
top of Antoine Pichot's v3 OV7251 series [1]:

1. Issue software reset (0x0103 = 0x01) explicitly in
   ov7251_set_power_on() and wait 5-10 ms before writing
   ov7251_global_init_setting[] so the sensor settles before the common
   register block is programmed.
2. Use pm_runtime_put_autosuspend() in ov7251_s_ctrl() and
   ov7251_s_stream() so the 1000 ms autosuspend window configured in
   probe is actually honored across stream restarts (preserving the
   common register state introduced in [1]).
3. Allow clock-noncontinuous on the CSI-2 endpoint in the ovti,ov7251
   Devicetree binding.
4. Support V4L2_MBUS_CSI2_NONCONTINUOUS_CLOCK by setting
   CLOCK_LANE_GATE (BIT(5)) in OV7251_MIPI_CTRL00 (0x4800) during
   power-on when requested by the CSI-2 endpoint.

[1] https://lore.kernel.org/linux-media/20261113024059.1087031-1-antoine.pichot@gmail.com/

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Changes in v3:
- Add patch 3/4 documenting clock-noncontinuous on the ovti,ov7251
  CSI-2 endpoint binding (Sakari Ailus).
- Collect Antoine Pichot's Tested-by tag on patch 2/4.
- Link to v2: https://patch.msgid.link/20261128-ov7251-strobe-ncont-v2-0-9428bbb6347e@gmail.com

Based-on: 20261113024059.1087031-1-antoine.pichot@gmail.com

Changes in v2:
- Rebase onto Antoine Pichot's v3 OV7251 series and drop patch 4/4
  (V4L2_CID_FLASH_STROBE_OE) in favor of Antoine's strobe control patch
  (Antoine Pichot).
- Move the software reset (0x0103 = 0x01) out of
  ov7251_global_init_setting[] and wait 5-10 ms before writing the
  global init table rather than after it (Antoine Pichot).
- Drop redundant pm_runtime_mark_last_busy() calls before
  pm_runtime_put_autosuspend() and point Fixes tag at commit
  207f4162f1c9 (Antoine Pichot).
- Program OV7251_MIPI_CTRL00 non-continuous clock gating once per
  power-on alongside the global init registers.
- Link to v1: https://patch.msgid.link/20261127-ov7251-strobe-ncont-v1-0-cefa8c6c020b@gmail.com

To: Sakari Ailus <sakari.ailus@linux.intel.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
To: Jacopo Mondi <jacopo@jmondi.org>
To: Todor Tomov <todor.too@gmail.com>
To: Daniel Scally <djrscally@gmail.com>
To: Andy Shevchenko <andriy.shevchenko@linux.intel.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
Cc: Mauro Carvalho Chehab <mchehab+samsung@kernel.org>
Cc: linux-media@vger.kernel.org
Cc: devicetree@vger.kernel.org

---
Robert Ijtsma (4):
      media: i2c: ov7251: wait for software reset before global init
      media: i2c: ov7251: use pm_runtime_put_autosuspend()
      media: dt-bindings: ovti,ov7251: allow clock-noncontinuous
      media: i2c: ov7251: support non-continuous MIPI clock mode

 .../devicetree/bindings/media/i2c/ovti,ov7251.yaml |  2 +
 drivers/media/i2c/ov7251.c                         | 45 ++++++++++++++++++----
 2 files changed, 39 insertions(+), 8 deletions(-)
---
base-commit: 299860c8390892ac175e8d3e13aa5b086c735dd1
change-id: 20261127-ov7251-strobe-ncont-188241b553be

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

