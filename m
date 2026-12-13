From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/2] i2c: mt65xx: Add MT6983
Date: Sun, 13 Dec 2026 14:03:53 +0530
Message-Id: <20261213-aries-i2c-v1-0-2fb1592c46cc@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBBA0avErBN0JImuEi3MxpoWFloRRHfPa
 vng8y9IFJkSNMUFkQ5OvIQMVRbgJhtGEjxkA0o0CpUW9s0FoxMetTVVLaXXPeR+jeT5/F5t9zv
 t/Uxuewdw3w/FyY4fbQAAAA==
X-Change-ID: 20261213-aries-i2c-f23a65800f3b
To: Qii Wang <qii.wang@mediatek.com>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-i2c@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150833; l=1048;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=CZKnuEwHPOnuATKh8T26LJFFkeyu3HeNrxH1IF6o0rs=;
 b=qoxOqb/xbh/JlrKBA1YeWms/w0ox6bngzwQKTP6cp+sveCIsk59LGHms03iCVhkE3IDiQuQSx
 3XxmRA/tHuFAgkXoItbJUKgMPMFlHHsjliE7lyNrCJ1IAhpR1Az9il0
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the I2C controllers of the MediaTek MT6983 (Dimensity 9000), and the
controllers of its SCP subsystem, which the AP shares with the SCP: they
have no DMA engine, and the AP has to route their interrupt to itself
and resume the arbitration with the SCP after errors. The MT6338 audio
codec of the OnePlus Pad is on one of them.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (2):
      dt-bindings: i2c: i2c-mt65xx: Add MT6983
      i2c: mt65xx: Add MT6983 SCP I2C controller support

 .../devicetree/bindings/i2c/i2c-mt65xx.yaml        |  15 +++
 drivers/i2c/busses/i2c-mt65xx.c                    | 142 +++++++++++++++++++--
 2 files changed, 145 insertions(+), 12 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-i2c-f23a65800f3b

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

