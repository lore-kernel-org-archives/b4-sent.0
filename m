From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH mt76 0/2] wifi: mt76: do not read the MMIO state on USB and
 SDIO devices
Date: Mon, 14 Dec 2026 20:11:11 -0500
Message-Id: <20261214-b4-disp-a0e973f2-v1-0-066a18287ea7@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QrCMAwAf2Xk2UCbjY75K+LD2qQawTmaKYOxf
 1/Vxzu428CkqBicmw2KfNT0NVXwpwbSfZxugsqVgRwFT77D2CGrzTg6Gfo2E+bkWuYwcHQENZu
 LZF1/yws8lz7A9W/tHR+Slu8N9v0A34LCl3oAAAA=
X-Change-ID: 20261214-b4-disp-a0e973f2-fc03dd69db02
To: Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: linux-mediatek@lists.infradead.org, 
 Peter Chiu <chui-hao.chiu@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Sujuan Chen <sujuan.chen@mediatek.com>, linux-wireless@vger.kernel.org, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797297071; l=2652;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=Hs5xafpHcGR+E/er0kjJTNGe0mGAf5bpsAXR7XEPHwo=;
 b=dza5xR7qfPGQFHep8uFn/wo/oIx2jcRwtPo2IIlAdAzGPxkOiJsLETmDDJgLlsAJajbzzLeLq
 SWkgjXcmeNTBny3C/hN4k8ysxVDVqTRjPdEjeEasKDz5mPa2SJaCn+G
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

struct mt76_dev keeps the MMIO, USB and SDIO state in one union. Some
code that runs for every bus reads the MMIO part without checking the
bus first. On a USB or SDIO device, that code reads fields of struct
mt76_usb or struct mt76_sdio instead. Commits 5683e1488aa9 ("wifi: mt76:
connac: do not check WED status for non-mmio devices") and 7981aca2bd28
("wifi: mt76: restrict NPU/PPE active checks to MMIO devices") fixed
some of these reads. These two patches, on the mt76 tree (b46b0a6506b6),
fix the ones that are left:

  1/2  mt76_npu_deinit() can pass a field of struct mt76_usb to
       airoha_npu_put() or airoha_ppe_put_dev(): an oops when the USB
       device is removed
  2/2  the WED checks in the RX and TX paths read a field of the bus
       struct: RX frames can skip mt76_rx_aggr_reorder()

The two do not depend on each other. Each bug needs a config symbol: for
1/2, CONFIG_MT76_NPU without CONFIG_NET_MEDIATEK_SOC_WED; for 2/2,
CONFIG_NET_MEDIATEK_SOC_WED. Which field each one reads also depends on
the layout of struct mutex and struct mt76_usb, so the effect changes
between kernel versions. Each patch's notes, below its --- line, give
the layouts and the before and after results.

Tested with a software model of the MT7921U (raw_gadget on dummy_hcd)
under KASAN. 1/2: in two kernels built with the NPU symbols, v7.4-rc5
and v7.0 plus 7981aca2bd28, and with the mt76 directory from the mt76
tree built on that v7.4-rc5 kernel. 2/2: on the mt76 tree and on v7.0
plus 7981aca2bd28, with only the mt76 directory built with the WED
symbol.

With every mt76 driver enabled (139 objects, x86_64, neither symbol
set), the mt76 directory compiles with W=1 and passes sparse (C=2)
without a warning, before and after 2/2. npu.c is not built in that
config; the test kernels for 1/2 compiled it with CONFIG_WERROR.

With both patches applied, I found no other read of dev->mmio in code
that a USB or SDIO device runs (by reading the mt76 directory at
b46b0a6506b6).

---
Bryam Vargas (2):
      wifi: mt76: release the NPU state only for MMIO devices
      wifi: mt76: check the WED state only for MMIO devices

 drivers/net/wireless/mediatek/mt76/mac80211.c        | 3 ++-
 drivers/net/wireless/mediatek/mt76/mt76_connac_mac.c | 2 +-
 drivers/net/wireless/mediatek/mt76/npu.c             | 4 ++++
 drivers/net/wireless/mediatek/mt76/tx.c              | 3 ++-
 4 files changed, 9 insertions(+), 3 deletions(-)
---
base-commit: b46b0a6506b6880c791b38c115ee236fcba2d65d
change-id: 20261214-b4-disp-a0e973f2-fc03dd69db02

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

