From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH RFC 0/3] drm/tiny: GPIO-backed parallel DBI display on the
 Securifi Almond+
Date: Thu, 10 Dec 2026 22:54:32 +0300
Message-Id: <20261210-b4-almondplus-drm-gpio-rfc-v1-0-fe9a4d2abd2f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2PTWoDMQxGrzJ4XYPt8ThytoUeoNuShaSRE5fMT
 +2ZUgi5e900IASfeDxJN1WlZKnq2N1Uke9c8zK3YF86xRecz6Lz2LJyxgXrrNHkNV6nZR7X617
 1WCZ9XvOiS2KNhxidRbDBgmqCtUjKPw/5h3p/e1Wn/2Hd6VN4+9M+sSJfe1u9PVnCKpqXacrbs
 XPRIUcKsU9omGnwFql1DgZhMIdWLH3wDxVufGkXtwdMAxKFAKk3yMCOB+op8OA8W2BEAAPs1el
 +/wVuzmfkBQEAAA==
X-Change-ID: 20261210-b4-almondplus-drm-gpio-rfc-a79921a81618
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jessica Zhang <jesszhan0024@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796932472; l=2259;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=YkNb9T8YWzXSjdBOOZA+38o1omTVK+9J4GXYEKdEZM4=;
 b=GfDDZIxEKkNEf0wZ4v+Vo4EqDcWbcS0yEMENlmNbefqpXeOKUr4YWxMM70sfee/3i742M6C5Y
 6SaZNaOgdnaAX1Ai4vvrHLXRqVNziE7lyF/evX7NVOQrswR5XZc3c+6
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Almond+ has a fixed 480x320 LCD with an ILI9488 on a parallel
8080-style bus. Commands and parameters use the low eight data lines,
while RGB565 pixels use all sixteen. RD remains inactive. The panel
can use the DBI helpers for format conversion and damage transfers.
The first patch propagates window setup failures and allows the
command error path to run with a non-SPI transport.

I'd appreciate feedback on whether drm/tiny and a transport local to
the driver are the right shape for this board, particularly how to
represent parallel DBI when the connector and controller are fixed.
The series uses the standard GPIO consumer API. The board DTS and
Cortina-specific transfer optimization are outside this RFC.

The board ran the GPIO driver on an earlier v7.4-rc4 integration.
The tested path completed full-screen KMS updates and backlight
cycling. Eight steady full-screen updates averaged 384 ms. This
covers the board's normal GPIO timing, with no external timing
capture at the panel connector.

The devicetree schema has one dependency, the Securifi vendor prefix
in the already-posted Cortina platform series. The driver needs no
other patches from that series to build.

Link: https://lore.kernel.org/r/20261209-cs75xx-platform-v10-1-157c730d7a41@gmail.com
---
Fil Dunsky (3):
      drm/mipi-dbi: Handle command errors on non-SPI buses
      dt-bindings: display: Describe the Securifi Almond+ LCD
      drm/tiny: Add a driver for the Securifi Almond+ LCD

 .../display/panel/securifi,almondplus-panel.yaml   |  90 +++++
 MAINTAINERS                                        |   7 +
 drivers/gpu/drm/drm_mipi_dbi.c                     |  30 +-
 drivers/gpu/drm/tiny/Kconfig                       |  14 +
 drivers/gpu/drm/tiny/Makefile                      |   1 +
 drivers/gpu/drm/tiny/almondplus-panel.c            | 413 +++++++++++++++++++++
 include/drm/drm_mipi_dbi.h                         |   6 +-
 7 files changed, 546 insertions(+), 15 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261210-b4-almondplus-drm-gpio-rfc-a79921a81618
prerequisite-patch-id: 104c6fb668f30ac8c2c5b3b6c524c18caa8808c4

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

