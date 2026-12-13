From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/6] Add the MediaTek MT6983 SCP and its sensor hub
Date: Sun, 13 Dec 2026 14:04:52 +0530
Message-Id: <20261213-aries-scp-v1-0-c971ecd4f07f@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrDXREdK4ilhUO2UskA4iEXdXL
 F/y8y8QikwCTXZBpIOFlzlB5xm40c4DKfbJgAXWGnWp7JsrcasKPQaD3lZkakj9Ginw+b3a7rf
 s/URuewdw3w/CIGhpbQAAAA==
X-Change-ID: 20261213-aries-scp-fb2f82da5e86
To: Jassi Brar <jassisinghbrar@gmail.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jjian Zhou <Jjian.Zhou@mediatek.com>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150893; l=1944;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=wDtfvQqulKvLcnJ47KHaobdnmrF6wdWo0Xs2jIEYqb8=;
 b=vqTK2gLSnU/t8ux1w66yhsbM7obZizxAdpO86dBOdK3Sr0bkAUTJhwCDb6Pd+wr/UpNMFjHet
 ZQYJIZHlRWAAMQSNWNVfFhFfzBvgvDll0RzT4cpMtv6tC935oFq3c5y
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The sensors of MediaTek phone SoCs are read by the firmware of the System
Companion Processor. Add the MT6983 SCP (tinysys firmware), the MCUPM
timer synchronization its CPU idle needs, and an IIO driver for the
sensor hub.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (6):
      dt-bindings: mailbox: mediatek,mt8196-vcp-mbox: Add MT6983
      dt-bindings: soc: mediatek: Add the MT6983 tinysys SCP
      soc: mediatek: Add the MT6983 tinysys SCP driver
      dt-bindings: soc: mediatek: Add the MT6983 MCUPM timesync
      soc: mediatek: Add the MT6983 MCUPM timesync
      iio: common: Add the MediaTek SCP sensor hub

 .../bindings/mailbox/mediatek,mt8196-vcp-mbox.yaml |   11 +-
 .../mediatek/mediatek,mt6983-mcupm-timesync.yaml   |   36 +
 .../soc/mediatek/mediatek,tinysys-scp.yaml         |   87 ++
 MAINTAINERS                                        |   16 +
 drivers/iio/common/Kconfig                         |    1 +
 drivers/iio/common/Makefile                        |    1 +
 drivers/iio/common/mtk_scp_sensorhub/Kconfig       |   15 +
 drivers/iio/common/mtk_scp_sensorhub/Makefile      |    1 +
 .../common/mtk_scp_sensorhub/mtk_scp_sensorhub.c   | 1048 ++++++++++++++++++++
 drivers/soc/mediatek/Kconfig                       |   20 +
 drivers/soc/mediatek/Makefile                      |    2 +
 drivers/soc/mediatek/mtk-mcupm-timesync.c          |  132 +++
 drivers/soc/mediatek/mtk-tinysys-scp.c             |  502 ++++++++++
 include/linux/soc/mediatek/mtk-tinysys-scp.h       |   49 +
 14 files changed, 1918 insertions(+), 3 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-scp-fb2f82da5e86

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

