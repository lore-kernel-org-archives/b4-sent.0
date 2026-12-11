From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH RFC v2 0/5] drm/tiny: GPIO-backed parallel DBI display on
 the Securifi Almond+
Date: Fri, 11 Dec 2026 16:23:50 +0300
Message-Id: <20261211-b4-almondplus-drm-gpio-rfc-v2-0-b018f31ac0bf@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42Q0WrEIBBFfyX4XIsa4+o+FQr7AX0t+zBONHGJS
 VaT0LLk32vT/YDCMHCHy50z8yDZpeAyOVcPktwWcpjGIsRLRbCHsXM0tEUTwYTigjNqJYUhTmM
 7D2umbYq0m8NEk0cKJ2MEB80V16QEzMn58HWEf5KPyzu5/g3zam8Ol9/Ypy25+1pWL0+vhewoT
 jGGpaAYAWisMrUHhmgbycGWjoqBbtipFLpaySMKFuwL8bnirBi8VUr7mgFqFNjY2ipshESuEUB
 rplEeTH3Iy5S+jyds/ED4z70bp4x6Z0C2Amwr/FsXIQyvhZxc933/AWGAgVNdAQAA
X-Change-ID: 20261210-b4-almondplus-drm-gpio-rfc-a79921a81618
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Noralf_Tr=C3=B8nnes?= <noralf@tronnes.org>, 
 Thierry Reding <treding@nvidia.com>, Linus Walleij <linusw@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jessica Zhang <jesszhan0024@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796995430; l=2638;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=bRP7y3Ln2j6wlfmONQp5cOroEzHYnXt1lwM+LPaq9A4=;
 b=0/RYdtZwvPDhk6WQcaByLwYUY4oxbyq9h997ckmC/KMLSilcyWEdTTooCNLbPfe5+8Jhxe6nV
 m9f8LHpft/BDBflYA3UUpHR3W33E4TMqhLVdk8gDI3RjYuTcdr2pmZq
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Almond+ has a fixed 480x320 LCD with an ILI9488 on a parallel
8080-style bus. Commands and parameters use the low eight data lines,
while RGB565 pixels use all sixteen. The driver uses the standard GPIO
consumer API and the MIPI DBI helpers. The board DTS and the local
Cortina-specific transport optimization are outside this RFC.

Feedback on the placement in drm/tiny and on the local parallel DBI
transport is welcome. The binding requires the already-posted Securifi
vendor prefix; the driver needs no other patches from that series.

Built for ARM with SPI enabled, and with SPI disabled for both built-in
and module configurations. On Almond+ the GPIO path completed nine
480x320 KMS updates, an explicit CRTC disable/enable and backlight
cycling. Normal driver unbind turned off the backlight. After rebind,
three further full-screen commits passed. The test read back backlight
power through sysfs and checked the GPIO output level after unbind.
These checks did not include panel pixel readback.

Changes in v2:
- Split the set-window error fix, transport-independent logging and
  the SPI-disabled build cleanup into separate DBI changes.
- Skip updates while hardware enable has failed and serialize display
  disable with DRM unplug. Turn off the backlight and assert reset
  on normal driver removal.
- Link to v1: https://patch.msgid.link/20261210-b4-almondplus-drm-gpio-rfc-v1-0-fe9a4d2abd2f@gmail.com

Link: https://lore.kernel.org/r/20261209-cs75xx-platform-v10-1-157c730d7a41@gmail.com

---
Fil Dunsky (5):
      drm/mipi-dbi: Stop pixel writes when window setup fails
      drm/mipi-dbi: Log command failures without an SPI dependency
      drm/mipi-dbi: Build the default read command list with SPI
      dt-bindings: display: Describe the Securifi Almond+ LCD
      drm/tiny: Add a driver for the Securifi Almond+ LCD

 .../display/panel/securifi,almondplus-panel.yaml   |  90 +++++
 MAINTAINERS                                        |   7 +
 drivers/gpu/drm/drm_mipi_dbi.c                     | 107 ++---
 drivers/gpu/drm/tiny/Kconfig                       |  14 +
 drivers/gpu/drm/tiny/Makefile                      |   1 +
 drivers/gpu/drm/tiny/almondplus-panel.c            | 442 +++++++++++++++++++++
 include/drm/drm_mipi_dbi.h                         |  13 +-
 7 files changed, 622 insertions(+), 52 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261210-b4-almondplus-drm-gpio-rfc-a79921a81618
prerequisite-patch-id: 104c6fb668f30ac8c2c5b3b6c524c18caa8808c4

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

