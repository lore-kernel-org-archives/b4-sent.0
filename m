From: Yuanjiang Li <yuanjiang.li@amlogic.com>
Subject: [PATCH 0/2] Add support for Amlogic W165X1 family
Date: Thu, 31 Dec 2026 22:16:24 +0800
Message-Id: <20261231-amlogic-w165x1-v1-0-547e6d36a35c@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALhjNmsC/x3MQQqAIBBA0avErBMaowm6SrQIHWugNBRKkO6et
 HyL/wskjsIJpqZA5FuSBF+BbQNmX/3GSmw16E4T6h7Veh5hE6MepCGj0ma0IzkmawhqdEV2kv/
 hvLzvB043cpVgAAAA
X-Change-ID: 20261231-amlogic-w165x1-2c7d76fe6dc6
To: Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Johannes Berg <johannes@sipsolutions.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-wireless@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Yuanjiang Li <yuanjiang.li@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798726626; l=2573;
 i=yuanjiang.li@amlogic.com; s=20261231; h=from:subject:message-id;
 bh=oxnpWn4mzhpXkXG029nyWAMAAyCit05dc9CAMYBNZfI=;
 b=X3RStwHkeOCqINztR/ZawNBOpTRjWCve3sq19VIeqZJTlRihIGhBQ39ElSKZjIbO02aucN/+A
 IcLDKubfLLBAd93/T1P7d0KNu46HjIlf/mwRcPUA958YUq+Wd0Cz+fH
X-Developer-Key: i=yuanjiang.li@amlogic.com; a=ed25519;
 pk=ufEk4kD2Osp5lVLYZEa4mcIHqsisXGf23J0wOuS4bdg=
X-Endpoint-Received: by B4 Relay for yuanjiang.li@amlogic.com/20261231 with auth_id=2061
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the driver and dt-binding document for Amlogic W165X1 family chipset.

Signed-off-by: Yuanjiang Li <yuanjiang.li@amlogic.com>
---
Xianwei Zhao (1):
      dt-bindings: net: wireless: Add Amlogic W165X1 Wi-Fi family

Yuanjiang Li (1):
      wifi: amlogic: Add Amlogic W165X1 driver

 .../bindings/net/wireless/amlogic,w165s1-wifi.yaml |   76 ++
 MAINTAINERS                                        |    8 +
 drivers/net/wireless/Kconfig                       |    1 +
 drivers/net/wireless/Makefile                      |    1 +
 drivers/net/wireless/amlogic/Kconfig               |   17 +
 drivers/net/wireless/amlogic/Makefile              |    3 +
 drivers/net/wireless/amlogic/w165x1/Kconfig        |   32 +
 drivers/net/wireless/amlogic/w165x1/Makefile       |    9 +
 drivers/net/wireless/amlogic/w165x1/aml.h          |  299 +++++
 drivers/net/wireless/amlogic/w165x1/cali.c         |  990 ++++++++++++++
 drivers/net/wireless/amlogic/w165x1/cmdevt.c       | 1357 ++++++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/cmdevt.h       |  467 +++++++
 drivers/net/wireless/amlogic/w165x1/efuse.c        |  313 +++++
 drivers/net/wireless/amlogic/w165x1/fw.h           | 1183 +++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/fw_load.c      |  358 ++++++
 drivers/net/wireless/amlogic/w165x1/hif.h          |  340 +++++
 drivers/net/wireless/amlogic/w165x1/init.c         |  630 +++++++++
 drivers/net/wireless/amlogic/w165x1/irq.c          |   82 ++
 drivers/net/wireless/amlogic/w165x1/mac.c          |  471 +++++++
 drivers/net/wireless/amlogic/w165x1/mac.h          |  139 ++
 drivers/net/wireless/amlogic/w165x1/msg.c          |  157 +++
 drivers/net/wireless/amlogic/w165x1/msg.h          |  122 ++
 drivers/net/wireless/amlogic/w165x1/rx.c           |  357 +++++
 drivers/net/wireless/amlogic/w165x1/rx.h           |   32 +
 drivers/net/wireless/amlogic/w165x1/sdio.c         | 1030 +++++++++++++++
 drivers/net/wireless/amlogic/w165x1/sdio.h         |   81 ++
 drivers/net/wireless/amlogic/w165x1/tx.c           | 1154 +++++++++++++++++
 drivers/net/wireless/amlogic/w165x1/tx.h           |  117 ++
 drivers/net/wireless/amlogic/w165x1/tx_mpdu.c      |  233 ++++
 drivers/net/wireless/amlogic/w165x1/usb.c          |  970 ++++++++++++++
 drivers/net/wireless/amlogic/w165x1/usb.h          |   77 ++
 31 files changed, 11106 insertions(+)
---
base-commit: 73726e7bf8e67ff0c71e4034a23d16afb6412304
change-id: 20261231-amlogic-w165x1-2c7d76fe6dc6

Best regards,
-- 
Yuanjiang Li <yuanjiang.li@amlogic.com>

