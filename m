From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Arec Kao <arec.kao@intel.com>, Mauro Carvalho Chehab <mchehab@kernel.org>, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
Cc: Jialin Yang <zeshimengxin71453@gmail.com>
Subject: [PATCH v2 0/2] media: i2c: ov13b10/ov8856: implement get_selection
 pad op
Date: Fri, 18 Dec 2026 18:21:20 +0800
Message-Id: <20261218-ov13b10-ov8856-get-selection-v2-0-c137ffb247a5@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797589280; l=2235;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=sbzqRnTIYJ7kUjbehMCoYZ5rWx0+08Jlc4mE5VnXCKY=;
 b=o71VtT3VXdwAQ5EQUrDNwx5mPXHwvFu1ZCxnDd0nosaHHNyvLvqt32+vemnNrqeIvY/+eWgYz
 4RWnRm9wVJnDQGCaBfTPdYN7iNrzWTnj1LlLULnX7DOCrWdR0uuCIXV
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Both the OV13B10 and OV8856 sensor drivers lack the V4L2 subdev
get_selection pad operation.  libcamera consequently logs ENOTTY for
targets CROP_BOUNDS (2), CROP_DEFAULT (1) and CROP (0) and falls back
to guessed pixel array dimensions.

Patch 1 implements ov13b10_get_selection() and per-mode crop data for
OV13B10.  Patch 2 does the same for OV8856.  Each driver reports
V4L2_SEL_TGT_NATIVE_SIZE, V4L2_SEL_TGT_CROP_BOUNDS,
V4L2_SEL_TGT_CROP_DEFAULT and per-mode V4L2_SEL_TGT_CROP for active and
try states.  Crop rectangles are derived from the sensor window
registers (0x3800..0x3814) in native array coordinates, and try crop is
initialized on open and updated on V4L2_SUBDEV_FORMAT_TRY.

The patches are based on the media-committers.git next branch at
<fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa> (they also apply to
torvalds/linux master at <93204efc930bd7e1d6c4ac323e77b7d1bd856023>).

The corresponding downstream implementation was tested on Xiaomi Mi Pad
5 Pro (xiaomi-elish, SM8250, CSOT panel):
- libcamera 0.7.2 no longer logs "Unable to get rectangle 2/1/0 ...
  Inappropriate ioctl for device" for either sensor and no longer falls
  back to uncalibrated.yaml.
- cam -c1 -p reports OV13B10 PixelArrayActiveAreas=(16,16)/4208x3120;
  cam -c2 -p reports OV8856 active area (8,8)/3280x2464.
- Camera enumeration and PipeWire video capture paths were exercised on
  the device.

Changes in v2:
- Rebased onto media-committers.git next at
  <fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa>, as requested by the media
  CI robot.
- Resent as clean plain-text patches without mail-client line wrapping;
  no functional changes from v1.
- v1:
  https://lore.kernel.org/r/CAJ5MVFJB=-uNBm2gErKXbzoZgoEpFV14bJtzFVdc+F=o8RUSAA@mail.gmail.com/

Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>

Jialin Yang (2):
  media: i2c: ov13b10: implement get_selection pad op
  media: i2c: ov8856: implement get_selection pad op

 drivers/media/i2c/ov13b10.c | 91 ++++++++++++++++++++++++++++++++++++-
 drivers/media/i2c/ov8856.c  | 88 ++++++++++++++++++++++++++++++++++-
 2 files changed, 177 insertions(+), 2 deletions(-)


base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
-- 
2.56.1


