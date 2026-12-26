From: Chris Jean <gaarai@gaarai.com>
Subject: [PATCH 0/3] drm/panel: st7703: Add Aislpc R36Max panel
Date: Sat, 26 Dec 2026 11:33:04 -0600
Message-Id: <20261226-r36max-st7703-v1-0-cf923fe4b369@gaarai.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5AMBBA4avIrDWpIW3iKmJRNRiJn3QQibi7Y
 vkt3rtAKDAJlMkFgQ4WXuaILE3AD27uSXEbDajRZIhGhdxM7lSyWatzVejGd8ahts5CbNZAHZ/
 fr6p/y96M5Ld3Avf9AEd4oYZxAAAA
X-Change-ID: 20261226-r36max-st7703-40bcf6a207a7
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Purism Kernel Team <kernel@puri.sm>, Ondrej Jirman <megi@xff.cz>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Chris Jean <gaarai@gaarai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798306384; l=2613;
 i=gaarai@gaarai.com; s=20261226; h=from:subject:message-id;
 bh=Uz10HFnlQhwwNXUxcTfJEuP4LNSfLr/OTjOL/LOpN7s=;
 b=FqZ0pIBCAVHgu/yW+ywkpoybjDSl95VEH0Tu4GY0WDuD0JAKxGn8wdvDnaEYNQ29VWR+z7jEu
 Iclt6XOmtHgAKdf4F556DFl7k1o5by8qDSsnimHQWPJ33rzsUAlfcb6
X-Developer-Key: i=gaarai@gaarai.com; a=ed25519;
 pk=Jlsngc10KV90nc06Nn2tgbDIar86dSCWeODyZ3qZxGw=
X-Endpoint-Received: by B4 Relay for gaarai@gaarai.com/20261226 with auth_id=2001
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Aislpc R36Max is an RK3326 handheld game console with a 4.0" 720x720
MIPI DSI panel driven by a Sitronix ST7703. This series adds the panel to
the st7703 driver.

Since commit a8e72d97ce2e ("drm/panel: st7703: move init commands to
prepare()"), the init sequence is sent before the video stream starts,
which this panel needs. Two things still differ from the panels the
driver already supports, and both are needed for a picture:

- sleep out and display on must also be sent from prepare, before the
  video stream starts, as the vendor kernel does. With the current
  driver flow (sleep out and display on from enable) the panel keeps
  showing a stale frame. Patch 3 adds a display_on_in_prepare flag to
  the panel description; it is only set for this panel, so the other
  panels are unchanged.
- the DSI clock has to be non-continuous.

The board device tree will follow in a separate series.

Testing: the driver code of patch 3, unchanged, backported to 6.18 and
run on an R36Max: picture on a cold power-on, on a warm restart and
after resume from suspend to RAM, each checked by a camera with button
presses moving a menu. The same panel description without the flag
showed no live picture after a warm restart. On this mainline base: the
driver builds for arm64 with W=1 and no warnings, and checkpatch
--strict is clean.

AI assistance: this series was prepared with an AI coding assistant,
Claude Code (Claude Opus 5.5), working on a port of an open-source
handheld firmware to this device. I asked it to bring up the panel on
mainline drivers, then to prepare the change for upstream. It found the
required differences by experiments on the device (several kernels
tried one after another, with the screen checked by a camera), took the
init sequence and timings from the vendor device tree, and wrote the
code and these messages. I reviewed the series, tested it on my device,
and am responsible for it.

Signed-off-by: Chris Jean <gaarai@gaarai.com>
---
Chris Jean (3):
      dt-bindings: vendor-prefixes: Add Aislpc
      dt-bindings: display: panel: rocktech,jh057n00900: Add Aislpc R36Max panel
      drm/panel: st7703: Add Aislpc R36Max panel

 .../display/panel/rocktech,jh057n00900.yaml        |  2 +
 .../devicetree/bindings/vendor-prefixes.yaml       |  2 +
 drivers/gpu/drm/panel/panel-sitronix-st7703.c      | 92 ++++++++++++++++++++++
 3 files changed, 96 insertions(+)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261226-r36max-st7703-40bcf6a207a7

Best regards,
--  
Chris Jean <gaarai@gaarai.com>

