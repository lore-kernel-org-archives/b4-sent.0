From: Petr Hodina <petr.hodina@protonmail.com>
Subject: [PATCH v2 0/4] video: make the alpha byte of 32-bit pixels
 configurable
Date: Sat, 19 Dec 2026 13:49:04 +0100
Message-Id: <20261219-b4-simplefb-a8r8g8b8-v2-0-6d209b8ae432@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ6CMBBFr0Jm7Zi2wdK48h6GRVsGGAOUtEg0h
 LsLGHcuX/L/ewskikwJrtkCkWZOHIYN1CkD39qhIeRqY1BCaSmkRpdj4n7sqHZoTTSNcQZV5Qv
 hSOe1d7Bdx0g1vw7tvfxyeroH+Wl37YuW0xTi++jOct/9EsX/xCxRoqeCjNBG2Yu/jTFMYegtd
 2cfeijXdf0ALsoyn88AAAA=
X-Change-ID: 20261016-b4-simplefb-a8r8g8b8-2dc70be64fcb
To: u-boot@lists.u-boot-project.org
Cc: Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Tom Rini <trini@konsulko.com>, 
 Igor Belwon <igor.belwon@mentallysanemainliners.org>, 
 Aelin Reidel <aelin@mainlining.org>, Luca Weiss <luca.weiss@fairphone.com>, 
 Simon Glass <sjg@chromium.org>, Heinrich Schuchardt <xypron.glpk@gmx.de>, 
 Quentin Schulz <quentin.schulz@cherry.de>, David Heidelberg <david@ixit.cz>, 
 Petr Pavlata <petr@acrux.cz>, Petr Hodina <petr.hodina@protonmail.com>, 
 David Lechner <dlechner@baylibre.com>, 
 Julien Stephan <jstephan@baylibre.com>, Johan Jonker <jbx6244@gmail.com>, 
 Shahriyar Jalayeri <shahriyar@byteray.co.uk>, 
 Aristo Chen <aristo.chen@canonical.com>, 
 Daniel Golle <daniel@makrotopia.org>, 
 Casey Connolly <casey.connolly@linaro.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797684561; l=2086;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=ItkM5t/L88qHhcyZbm/TZYSBUJvGu0tt4/VSTPUnv8U=;
 b=p4eTRyX5ssqzDTbarhs7+uqmwv0zZ6XSEWoKAQk5BXo/+m+3W9rIIaDeRYUFM5o1ycXYMcIWZ
 RIxfYZO9UebC068KTuGmup9WgJyPzBiHwDLAggQg6btOntGfmrgR+Ro
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A simple-framebuffer node with format "a8r8g8b8" such as the one on the
Xiaomi Redmi Note 8 Pro (begonia) stays black as U-Boot leaves the alpha
byte zero and the display hardware blends the layer as fully transparent.

Add CONFIG_VIDEO_ALPHA to set that byte. It defaults to 0 so affected
boards need to set it to 0xff.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
Changes in v2:
- Drop VIDEO_A8R8G8B8 and the simplefb.c change
- Add CONFIG_VIDEO_ALPHA, default 0, for console colours and bitmaps
- Fix TrueType text with a non-zero alpha byte
- Replace the comma-operator ternary in video_bmp.c
- Add tests for bitmaps and TrueType text on a 32bpp display
- Link to v1: https://patch.msgid.link/20261017-b4-simplefb-a8r8g8b8-v1-1-ce7e80682a5c@protonmail.com

To: u-boot@lists.u-boot-project.org
Cc: Anatolij Gustschin <ag.dev.uboot@gmail.com>
Cc: Tom Rini <trini@konsulko.com>
Cc: Petr Hodina <petr.hodina@protonmail.com>
Cc: David Lechner <dlechner@baylibre.com>
Cc: Julien Stephan <jstephan@baylibre.com>
Cc: Johan Jonker <jbx6244@gmail.com>
Cc: Shahriyar Jalayeri <shahriyar@byteray.co.uk>
Cc: Aristo Chen <aristo.chen@canonical.com>
Cc: Daniel Golle <daniel@makrotopia.org>
Cc: Casey Connolly <casey.connolly@linaro.org>

---
Petr Hodina (4):
      video: truetype: ignore the alpha byte of 32-bit colours
      video: make the alpha byte of 32-bit pixels configurable
      test: dm: video: check the alpha byte of bitmaps
      test: dm: video: check TrueType text on a 32bpp display

 configs/sandbox_defconfig        |   1 +
 drivers/video/Kconfig            |  12 +++
 drivers/video/console_truetype.c |  32 +++++--
 drivers/video/video-uclass.c     |   4 +-
 drivers/video/video_bmp.c        |  11 ++-
 test/dm/video.c                  | 188 +++++++++++++++++++++++++++++++++++++--
 6 files changed, 233 insertions(+), 15 deletions(-)
---
base-commit: 673981ba9307e7b48ff1ee7882535c1cc86cf49a
change-id: 20261016-b4-simplefb-a8r8g8b8-2dc70be64fcb

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

