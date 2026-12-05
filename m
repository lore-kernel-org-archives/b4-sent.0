From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: matthias.bgg@gmail.com, angelogioacchino.delregno@collabora.com, 
 robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org
Cc: rva333@protonmail.com, amergnat@baylibre.com, me@adomerle.pw, 
 devicetree@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, phone-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org
Subject: [PATCH v7 0/3] soc: mediatek: pwrap: Add MT6789 support
Date: Sat, 05 Dec 2026 02:55:22 +0000
Message-Id: <20261205025522.1434-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796439322; l=1483;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=ACeD5SWgyLj/KRPsTZx2H4mJmtkSXC5o4A4YCx6Y9/I=;
 b=/8ErLCpmuUIOUZkFXS3WwYm/YaqyG8Doiba5/C7dlAzz1jaQAA9lt+Qs16MQZTehGQg3t1eu3
 iuvjgCSpBcUCuTsvTh8S3Z5fE6pNo9yv3SDs+0/5gooWI1J2eEOU3SD
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series continues the MediaTek MT6789 (Helio G99/G99+/G100/G200,
MT8781) PMIC wrapper support originally posted by Arseniy Velikanov
(on CC). Original authorship and Signed-off-by are preserved on patches
1 and 3.

Changes since v6:
- Patch 2/3: tightened the commit message to clarify that only
  PWRAP_WDT_SRC_EN was written unconditionally on arbiter SoCs, while
  PWRAP_WDT_SRC_EN_1 was already gated by PWRAP_CAP_WDT_SRC1 and is
  moved into the !PWRAP_CAP_ARB block for consistency (per Sashiko AI
  review).

Previous versions:
- v1: https://lore.kernel.org/linux-mediatek/20250715225746.1321-1-me@adomerle.pw/
- v3: https://lore.kernel.org/r/20261126031001.27288-1-iasnezhkov@gmail.com
- v4: https://lore.kernel.org/r/20261127030009.10572-1-iasnezhkov@gmail.com
- v5: https://lore.kernel.org/r/20261128043629.67417-1-iasnezhkov@gmail.com
- v6: https://lore.kernel.org/r/20261205014926.58916-1-iasnezhkov@gmail.com

The v3-v7 rebases and arbiter fix were prepared with an AI coding
assistant.

Arseniy Velikanov (2):
  dt-bindings: soc: mediatek: pwrap: Add compatible for MT6789
  soc: mediatek: mtk-pmic-pwrap: Add MT6789 support

Ilia Snezhkov (1):
  soc: mediatek: mtk-pmic-pwrap: Skip WDT source and init on arbiter
    SoCs

 .../bindings/soc/mediatek/mediatek,pwrap.yaml |  1 +
 drivers/soc/mediatek/mtk-pmic-wrap.c          | 50 +++++++++++++++----
 2 files changed, 42 insertions(+), 9 deletions(-)

-- 
2.54.0 (Apple Git-157)

