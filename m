From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Arec Kao <arec.kao@intel.com>, Mauro Carvalho Chehab <mchehab@kernel.org>, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
Cc: Jialin Yang <zeshimengxin71453@gmail.com>
Subject: [PATCH v3 0/2] media: i2c: ov13b10/ov8856: implement get_selection
 pad op
Date: Mon, 21 Dec 2026 01:54:59 +0800
Message-Id: <20261220-ov13b10-ov8856-get-selection-v3-0-4ac935296ce1@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797789299; l=2592;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=5eTXCGtwl1XCu9FyNzrDjoBkw3KCqyqLcYouMRfJxYQ=;
 b=mBdMfC6dpOmwdXlzIQL1O7b10xlxhKzPaTzYX7yz6TEn5XKljpVlVxAd64uahVOmYDzs9bdp8
 1ouS4dsu8OiAnOUsBJok9Xf3In52kI1U4urUGyMx9pIViZeYs51Adp0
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
<fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa> and compile-tested with W=1
(both clang and gcc) against its updated 4-argument get_selection
v4l2_subdev_pad_ops signature.

The corresponding downstream implementation was tested on Xiaomi Mi Pad
5 Pro (xiaomi-elish, SM8250, CSOT panel):
- libcamera 0.7.2 no longer logs "Unable to get rectangle 2/1/0 ...
  Inappropriate ioctl for device" for either sensor and no longer falls
  back to uncalibrated.yaml.
- cam -c1 -p reports OV13B10 PixelArrayActiveAreas=(16,16)/4208x3120;
  cam -c2 -p reports OV8856 active area (8,8)/3280x2464.
- Camera enumeration and PipeWire video capture paths were exercised on
  the device.

Changes in v3:
- Updated ov13b10_get_selection() and ov8856_get_selection() to accept
  the new const struct v4l2_subdev_client_info *ci parameter in
  media-committers.git next, fixing the build errors reported by kernel
  test robot on v2.
- v2:
  https://lore.kernel.org/r/20261218-ov13b10-ov8856-get-selection-v2-0-c137ffb247a5@gmail.com/

Changes in v2:
- Rebased onto media-committers.git next at
  <fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa>, as requested by the media
  CI robot.
- Resent without mail-client line wrapping; no functional changes from v1.
- v1:
  https://lore.kernel.org/r/CAJ5MVFJB=-uNBm2gErKXbzoZgoEpFV14bJtzFVdc+F=o8RUSAA@mail.gmail.com/

Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>

Jialin Yang (2):
  media: i2c: ov13b10: implement get_selection pad op
  media: i2c: ov8856: implement get_selection pad op

 drivers/media/i2c/ov13b10.c | 92 ++++++++++++++++++++++++++++++++++++-
 drivers/media/i2c/ov8856.c  | 89 ++++++++++++++++++++++++++++++++++-
 2 files changed, 179 insertions(+), 2 deletions(-)


base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
-- 
2.56.1


