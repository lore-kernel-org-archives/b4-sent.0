From: Roman Vivchar <rva333@protonmail.com>
Subject: [PATCH 0/3] memory: mtk-smi: mt6797 support
Date: Wed, 02 Dec 2026 20:11:45 +0200
Message-Id: <20261202-6797-smi-v1-0-993ac3c36b8e@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKFrZm5prlucm6mbmmSSZGpqmWxqbm6kBFReUJSallkBNio6FsIvLk3
 KSk0uAelXqq0FANLS6sBsAAAA
X-Change-ID: 20261202-6797-smi-eb4b559c5772
To: Yong Wu <yong.wu@mediatek.com>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Rob Herring <robh@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796235251; l=1032;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=Acuwi95YTt3oFFW0rnI0yQbBLI87E+uAZa1xz7AkU4g=;
 b=4W7gbTErdEaT5AviWpmNdC9nN+sCN27BUycwuq8U6su5BWi+EcQn33QWpeUz3bUUax4hs4H/S
 BZ6pg2+vtMxDuWjCg/9m3sF/+xjE2t9AhFE/TxqkZaHJu4zONAi2oiB
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds mt6797 SMI common and SMI LARB support. SMI common
requires both dt-bindings and driver changes, while SMI LARB only needs
a dt-bindings update as it falls back to mt8167.

The support was tested on Xiaomi Redmi Note 4 (MTK) with out-of-tree
DRM support.

Based on Krzysztof's for-next tree.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
Roman Vivchar (3):
      dt-bindings: memory-controllers: mediatek,smi-larb: add mt6797
      dt-bindings: memory-controllers: mediatek,smi-common: add mt6797
      memory: mtk-smi: add mt6797 SMI common support

 .../bindings/memory-controllers/mediatek,smi-common.yaml |  5 ++++-
 .../bindings/memory-controllers/mediatek,smi-larb.yaml   |  4 ++++
 drivers/memory/mtk-smi.c                                 | 16 ++++++++++++++++
 3 files changed, 24 insertions(+), 1 deletion(-)
---
base-commit: 053e91673408465255387720172bce7c2ba20404
change-id: 20261202-6797-smi-eb4b559c5772

Best regards,
--  
Roman Vivchar <rva333@protonmail.com>

