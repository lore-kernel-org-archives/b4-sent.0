From: Roman Vivchar <rva333@protonmail.com>
Subject: [PATCH 0/3] pmdomain: mediatek: add mt6768 support
Date: Wed, 16 Dec 2026 22:31:11 +0200
Message-Id: <20261216-6768-pd-v1-0-290fc3556bfb@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4as0s9akrWjLVcSCGowFTYtIxN0Vy
 y/537sgYiCMULELAh4UaV0SZMbATe0yIqc+GZRQWiqpuTbact9zUwjMS4nOGgWp9gEHOr+nuvk
 d925Gt71zuO8HCeSza2sAAAA=
X-Change-ID: 20261216-6768-pd-750e391ec872
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Matthias Brugger <mbrugger@suse.com>, 
 linux-pm@vger.kernel.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797453089; l=999;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=cVs97XQmZKmhelwlZnpAWK4/NyXi2B2Ox7QPrdxF6fo=;
 b=ueH9PYeH+jK2X0bynRFfOJJgtY32QY9jkIIG4ANeHPUw1t0t/j3wIG27CH4S3fleEwBhqt1Pj
 tNrqBLhV4o8Dt9aaspXOMqKlAVjPFWM+vEUp71Hh3O+9U9Oc5b8L+l1
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for MediaTek mt6768 SoC power domains. It was
tested on Xiaomi Redmi Note 9 and Realme C3 with at least CONN, MM, ISP,
MFG, MFG_CORE0, MFG_CORE1 and MFG_ASYNC power domains.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
Roman Vivchar (3):
      dt-bindings: mfd: mediatek,mt8195-scpsys: add mt6768
      dt-bindings: power: mediatek,power-controller: add mt6768
      pmdomain: mediatek: add mt6768 support

 .../bindings/mfd/mediatek,mt8195-scpsys.yaml       |   1 +
 .../bindings/power/mediatek,power-controller.yaml  |  16 +-
 drivers/pmdomain/mediatek/mt6768-pm-domains.h      | 265 +++++++++++++++++++++
 drivers/pmdomain/mediatek/mtk-pm-domains.c         |   5 +
 .../power/mediatek,mt6768-power-controller.h       |  18 ++
 5 files changed, 304 insertions(+), 1 deletion(-)
---
base-commit: 25e3826fd0e2526f64bf8b664a2da5ea970c2ef0
change-id: 20261216-6768-pd-750e391ec872

Best regards,
--  
Roman Vivchar <rva333@protonmail.com>

