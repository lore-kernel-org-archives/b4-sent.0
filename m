From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH v2 0/5] iio: adc: mt6359-auxadc: VIN, temperature and
 descriptor fixes
Date: Sun, 13 Dec 2026 22:20:42 +0530
Message-Id: <20261213-aries-auxadc-fixes-v2-0-ff69f02bb14d@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NwQ6CMBBEf4Xs2RraaqOe/A/Doe4utiZS0gKBE
 P7dFu8eX+bNzAqJo+cEt2qFyJNPPnQZ1KECdLZ7sfCUGVStjFRSC1t0YcfZEorWzxmoZYt0Pl0
 MacjFPvIe5N6j+XEan2/GoSwVw/k0hLjsr5Ms3t+DSYpaaINEjPIqSd8X60I4YvhAs23bF9tgZ
 4XGAAAA
X-Change-ID: 20261213-aries-auxadc-fixes-dfeacd5486d3
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 =?utf-8?q?N=C3=ADcolas_F=2E_R=2E_A=2E_Prado?= <nfraprado@collabora.com>
Cc: linux-iio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>, 
 Jonathan Cameron <jic23@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180642; l=1928;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=yZJTN6n82+0binMWGKiJ1XdiUwiasG17M8+RvkViXKY=;
 b=a1NLM6G8fa2L9E2+FHX0J2r3Oa9ovMfbZUPgwpE0SFhB9yhRTgUgn+U+2OxOBZ+0XywxZvMSz
 jXmXCBqjRzPA+FP4xKaEPniwKYNxpUlW3G5f/sUmzVt7PUqVG89EM9e
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for the MT6357, MT6363 and MT6373 AUXADC support, found while
reading the board NTCs of the OnePlus Pad (MediaTek MT6983):
- the MT6357 dcxo_v channel has no descriptor, so reading it writes to
  register index 0 and a scale read divides by zero;
- the VIN input select register is missing from the MT6363 and MT6373
  register tables, so reading a VIN channel indexes past them;
- the VIN result is read from the wrong register;
- the MT6373 buck temperatures are read at the MT6363 offsets;
- the VIN pull-up stays connected when a conversion fails.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Changes in v2:
- New patch 1/5: reject channels without a descriptor (Sashiko).
- 2/5: the commit message describes the out of bounds read (Sashiko).
- 5/5: keep the pull-up result in its own variable instead of reusing
  adc_stop_err, and check the conversion error first, then the pull-up
  one, after the block (Andy). Add a Fixes tag.
- Link to v1: https://patch.msgid.link/20261213-aries-auxadc-fixes-v1-0-36cddec191d3@yahoo.com

---
Venkat Yadlapati (5):
      iio: adc: mt6359-auxadc: Reject channels without a descriptor
      iio: adc: mt6359-auxadc: Fix the MT6363 VIN input select register
      iio: adc: mt6359-auxadc: Fix the MT6363 and MT6373 VIN result register
      iio: adc: mt6359-auxadc: Fix the MT6373 buck temperature registers
      iio: adc: mt6359-auxadc: Disconnect the VIN pull-up on errors

 drivers/iio/adc/mt6359-auxadc.c | 55 ++++++++++++++++++++++-------------------
 1 file changed, 30 insertions(+), 25 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-auxadc-fixes-dfeacd5486d3

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

