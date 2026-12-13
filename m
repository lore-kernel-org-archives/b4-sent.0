From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/4] iio: adc: mt6359-auxadc: MT6363/MT6373 VIN and
 temperature fixes
Date: Sun, 13 Dec 2026 14:02:56 +0530
Message-Id: <20261213-aries-auxadc-fixes-v1-0-36cddec191d3@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSw6CMBAG4Ks0s7YJLdoQr2JcjJ1BhkU1LZAmD
 Xd3wOWX/9GgcBYucDcNMm9S5JMU7mIgTpjebIXU4DsfnHe9xaNuca1I0Y5SFTQyRrpdh0A96PC
 b+Qx093j+XdbXzHE5nmDff9DR+F52AAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150777; l=1273;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=/dQznxTGN90KmTr+fxjew+65LLPB0TfAkEYJ6VSx598=;
 b=q8GMH5m0dmJtVobyYx7fWprWFTxprl1wfB86arIjti1OsApgK3pseqqULan8d3MGyZGUEQlw8
 TjUrVA+bdASBdRtBUUMOY4NHFyhjrA7j+h9hRtP2E57vhnGgFizNeY5
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for the MT6363 and MT6373 AUXADC support, found while reading the
board NTCs of the OnePlus Pad (MediaTek MT6983):
- the VIN input select register is missing from the register table, so
  reading a VIN channel writes to register 0 of the PMIC;
- the VIN result is read from the wrong register;
- the MT6373 buck temperatures are read at the MT6363 offsets;
- the VIN pull-up stays connected when a conversion fails.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (4):
      iio: adc: mt6359-auxadc: Fix the MT6363 VIN input select register
      iio: adc: mt6359-auxadc: Fix the MT6363 and MT6373 VIN result register
      iio: adc: mt6359-auxadc: Fix the MT6373 buck temperature registers
      iio: adc: mt6359-auxadc: Disconnect the VIN pull-up on errors

 drivers/iio/adc/mt6359-auxadc.c | 49 +++++++++++++++++++++--------------------
 1 file changed, 25 insertions(+), 24 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-auxadc-fixes-dfeacd5486d3

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

