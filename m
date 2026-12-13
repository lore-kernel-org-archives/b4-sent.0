From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/4] clk: mediatek: Add MT6983
Date: Sun, 13 Dec 2026 14:03:37 +0530
Message-Id: <20261213-aries-clk-v1-0-040b3aa93f07@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqAIBAAvyJ7Tkijgr4SHVLX2goLrQjCv2d1n
 GGYGwJ6wgANu8HjSYFWl0BkDPTYuwE5mcQgc1kJKQrevznXy8yNULUpk66shdRvHi1d36vtfg6
 HmlDv7wBifAC3mkElbQAAAA==
X-Change-ID: 20261213-aries-clk-d1b7d52616ff
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, Eugen Hristev <ehristev@kernel.org>, 
 Chun-Jie Chen <chun-jie.chen@mediatek.com>
Cc: devicetree@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150817; l=2311;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=PbS2vVxyjkJhn1qB/iqDHqYj9L2quUmAJNi5t3RxK0g=;
 b=BgrUiYFYo7fCjBdP4IO+m69JXRmB7FklmHNuKs1UHdYKYTwxXy6XI0NhFu7ARTypvJvXLsMGl
 1zGpOWLYJX8AHM9yNK2RPudMpul0jeWhLRieFN1z7Q5q4GptL10WOZZ
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the clock controllers of the MediaTek MT6983 (Dimensity 9000): the
PLLs, topckgen, VLP and infra/peri gates, then the I2C, UFS and audio
controllers, and the display, camera and video codec subsystems.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (4):
      dt-bindings: clock: mediatek: Add MT6983 clock controllers
      clk: mediatek: Add MT6983 basic clock support
      clk: mediatek: Add MT6983 I2C, UFS and audio clock controllers
      clk: mediatek: Add MT6983 multimedia clock controllers

 .../bindings/arm/mediatek/mediatek,audsys.yaml     |    1 +
 .../bindings/clock/mediatek,mt6983-camsys.yaml     |   33 +
 .../bindings/clock/mediatek,mt6983-vdecsys.yaml    |   37 +
 .../bindings/clock/mediatek,mt6983-vencsys.yaml    |   46 +
 .../bindings/clock/mediatek,mt8186-clock.yaml      |    7 +
 .../bindings/clock/mediatek,mt8186-sys-clock.yaml  |    5 +
 drivers/clk/mediatek/Kconfig                       |   82 ++
 drivers/clk/mediatek/Makefile                      |   10 +
 drivers/clk/mediatek/clk-mt6983-apmixedsys.c       |  130 ++
 drivers/clk/mediatek/clk-mt6983-aud.c              |  131 ++
 drivers/clk/mediatek/clk-mt6983-cam.c              |   60 +
 drivers/clk/mediatek/clk-mt6983-disp.c             |  173 +++
 drivers/clk/mediatek/clk-mt6983-imp_iic_wrap.c     |   84 ++
 drivers/clk/mediatek/clk-mt6983-infra_ao.c         |  162 +++
 drivers/clk/mediatek/clk-mt6983-peri_ao.c          |  170 +++
 drivers/clk/mediatek/clk-mt6983-topckgen.c         | 1416 ++++++++++++++++++++
 drivers/clk/mediatek/clk-mt6983-ufs.c              |   73 +
 drivers/clk/mediatek/clk-mt6983-vdec.c             |  152 +++
 drivers/clk/mediatek/clk-mt6983-venc.c             |   73 +
 drivers/clk/mediatek/clk-mt6983-vlpckgen.c         |  247 ++++
 include/dt-bindings/clock/mediatek,mt6983-clk.h    |  501 +++++++
 include/dt-bindings/reset/mediatek,mt6983-resets.h |   20 +
 22 files changed, 3613 insertions(+)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-clk-d1b7d52616ff

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

