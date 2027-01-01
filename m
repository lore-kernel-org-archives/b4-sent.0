From: Edward Jessen <edwardjessen@gmail.com>
Subject: [PATCH 0/2] media: i2c: ak7375: Add Asahi Kasei AK7371 VCM support
Date: Fri, 01 Jan 2027 13:25:42 -0600
Message-Id: <20270101-ak7371-vcm-v1-0-cbd2bfee7e70@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBBA0V+RWWvS8UjDr4hF1ZQhHmkRifh3x
 fIs7r3Ak2PyUEYXODrY8zIHYByB6fXckeA2GBKZKIkShR5VqlAcZhJtkWFqsMitthCC1ZHl85t
 V9W+/NwOZ7T3AfT+83/+sbgAAAA==
X-Change-ID: 20270101-ak7371-vcm-d9413c195faf
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Tianshu Qiu <tian.shu.qiu@intel.com>
Cc: linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798831542; l=1973;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=0NLEoZxbSqHjLyz3nmYHD7194g1k1iPiHnMBJy87e4s=;
 b=Ssqk/nYUBQuXuomC2qo956Uvk6PHkzqIe1ekfAG3Ponz53IV1n7VZPRtIqL6twY3jAO59VEoA
 LvcZfqMLMdCCE8muzzfKOipBJI1LQKjftBfswoxV81e9h1zrh/U20qJ
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Asahi Kasei AK7371 10-bit voice coil
motor (VCM) lens actuator to the existing ak7375 driver and DT binding.

The AK7371 is used on the Motorola Moto X4 (sdm630-motorola-payton) rear
main camera (paired with Samsung S5K2L7 via lens-focus) and shares the
same I2C register layout and active/standby control register as AK7375
with 10-bit position resolution (0..1023, left-shifted by 6).

Verification:
- Tested live on Motorola Moto X4 (XT1900-1, 7.4.0-sdm660+): probes as
  MEDIA_ENT_F_LENS, links to S5K2L7 via MEDIA_LNK_FL_ANCILLARY_LINK, and
  passes a full focus_absolute sweep (0..1023) with zero I2C errors.
- scripts/checkpatch.pl --strict: 0 errors, 0 warnings, 0 checks.
- make dt_binding_check (dtschema 2026.12, yamllint 1.37.1): clean.
- make CHECK_DTBS=y qcom/sdm630-motorola-payton-boe.dtb: 0 warnings on
  ak7371.
- AK7345 and AK7375 hardware variants were not tested (unchanged).

Tool-Generated Content Disclosure:
- Tools used: Google Antigravity (binding addition, ak7371_cdef table,
  commit messages, and cover letter drafting), scripts/checkpatch.pl
  --strict, dt-validate / dt_binding_check, and CHECK_DTBS=y.
- Scope: Binding, driver table entry, commit messages, and cover letter
  drafted with AI assistance and reviewed, hardware-tested, and signed
  off by Edward Jessen.
- Not tested: AK7345 and AK7375 hardware variants (unchanged).

Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
Edward Jessen (2):
      dt-bindings: media: i2c: asahi-kasei,ak7375: Add AK7371
      media: i2c: ak7375: Add AK7371 VCM support

 .../devicetree/bindings/media/i2c/asahi-kasei,ak7375.yaml |  1 +
 drivers/media/i2c/ak7375.c                                | 15 +++++++++++++++
 2 files changed, 16 insertions(+)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20270101-ak7371-vcm-d9413c195faf

Best regards,
--  
Edward Jessen <edwardjessen@gmail.com>

