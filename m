From: Ben Grisdale <bengris32@protonmail.ch>
Subject: [PATCH 0/2] mmc: mtk-sd: Add support for MSDC on MT6797 SoC
Date: Wed, 02 Dec 2026 19:13:06 +0000
Message-Id: <20261202-mt6797-msdc-support-v1-0-1e78263a95c2@protonmail.ch>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrB0wQTT2KsVFk4w6ghoysQji3
 Rvr5sG3eP8JQpFJ4FWcEOnLwtuaocoC3PRZR0L22aAr3ag8uKSm7VpcxDuUPYQtJqyMsZ2tnTJ
 eQ36GSAMf/+q7fyy7ncmlOwXX9QO2DkeldwAAAA==
X-Change-ID: 20261202-mt6797-msdc-support-088b9b4c18d2
To: Chaotian Jing <chaotian.jing@mediatek.com>, 
 Ulf Hansson <ulfh@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Wenbin Mei <wenbin.mei@mediatek.com>
Cc: linux-mmc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796238801; l=882;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=uwprcOfqX+oCHQmHQPXP0cZtAicrFIXg5MXFQ4dOSGE=;
 b=quqY1H2lqpIh/Mkp9TGtYvck/zvGMHeYLPDCUA998GNjYijq8Lr2DuwgAcWosGxJEuh4kmTUt
 X2yZ/KnNwH1DMEi7r66zlTbMckBDNiE26o3X+iXXqs8ruO3Cm9im4E3
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patch series introduces required device tree compatible string
and platform data to support MSDC on the MT6797 SoC.

The associated device tree updates (adding MSDC nodes) will be submitted
in a later series that includes many fixups for the existing MT6797 device
tree.

This series has been tested on a 96boards Helio X20 development board.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
Ben Grisdale (2):
      dt-bindings: mmc: mtk-sd: Add MT6797 compatible
      mmc: mtk-sd: Add support for MT6797

 Documentation/devicetree/bindings/mmc/mtk-sd.yaml |  2 ++
 drivers/mmc/host/mtk-sd.c                         | 14 ++++++++++++++
 2 files changed, 16 insertions(+)
---
base-commit: d138596e9f822033490b2e577ec2ea64f2aa246c
change-id: 20261202-mt6797-msdc-support-088b9b4c18d2

Best regards,
--  
Ben Grisdale <bengris32@protonmail.ch>

