From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/3] Input: mtk-pmic-keys - Add MT6363
Date: Sun, 13 Dec 2026 14:04:18 +0530
Message-Id: <20261213-aries-keys-v1-0-1ba26a95e838@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM3QpAQBCG4VvRHNsy6y9uRQ5Yg6HQDiK5d4vDp
 77vvUDIMgnk3gWWdhaeJwf0PTB9NXWkuHEGHegENYaqeudqpFMURnFmqA5SbCNwh8VSy8cXK8r
 fstUDmfUtwH0/TlIv124AAAA=
X-Change-ID: 20261213-aries-keys-1459ceb071f4
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Chen Zhong <chen.zhong@mediatek.com>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150858; l=1215;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=dA64/HK4rFzBgiPhEOkiEIVpa/BSsu/WL8E8eZEgWbQ=;
 b=1hDE/EtGnWfxNvzr7ZYKOnYsR3Jtn5CmQytMPlxuyYLnHgMS89JZk5yMfS6bNs7nkN4ro4Atw
 ZOeWMS1S6ULDVKOAKR2cF1zRc06nPzA6iPOByLzHMAoDNiJW90ZY/hP
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the keys of the MT6363 SPMI PMIC (power and volume up on the OnePlus
Pad), after telling press from release by their interrupt, which the
slow SPMI status read can't do reliably.

The MT6363 keys are a child of the MediaTek SPMI PMIC MFD, which isn't
merged yet (AngeloGioacchino Del Regno's series, v12). These patches
build and apply on their own.

Tested on the OnePlus Pad, including power key wakeup from s2idle.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (3):
      dt-bindings: input: mediatek,pmic-keys: Add MT6363
      Input: mtk-pmic-keys - Tell press from release by the interrupt
      Input: mtk-pmic-keys - Add MT6363

 .../bindings/input/mediatek,pmic-keys.yaml         | 28 +++++++++++++
 drivers/input/keyboard/mtk-pmic-keys.c             | 48 +++++++++++++++++++---
 2 files changed, 70 insertions(+), 6 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-keys-1459ceb071f4

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

