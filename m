From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/3] spmi: mtk-pmif: Add MT6983
Date: Sun, 13 Dec 2026 14:03:48 +0530
Message-Id: <20261213-aries-spmi-v1-0-1a034162f18d@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nj3USQct3igtxMXQsL08QkY6NESzPTZCWghoKi1LTMCrBh0bEQfnF
 pUlZqcgnIBKXaWgDr1cOdbgAAAA==
X-Change-ID: 20261213-aries-spmi-885ab32a965c
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 =?utf-8?q?N=C3=ADcolas_F=2E_R=2E_A=2E_Prado?= <nfraprado@collabora.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Hsin-Hsiung Wang <hsin-hsiung.wang@mediatek.com>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150829; l=1322;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=wXbkE8t4vSE3WNSn1zR+5A68gFtoLooPPplSl19GgNs=;
 b=Dh0a3oy7h4YmjAeTRymSZY1RtB0i0CR3NbFsbjUeIwBtq2gUGYQsdgcstNEpMj4+GIsgZurl0
 MpQZuOWmpDMByhHFZTS9AGmyiYldsCIv2DXHXGpnkPNE3lnyKEbSihd
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the SPMI controller of the MediaTek MT6983 (Dimensity 9000), with
its RCS interrupt, through which its three PMICs (MT6363, MT6373,
MT6685) signal interrupts.

A fix first: only the first RCS status register is scanned until a
consumer maps an interrupt, so slaves without a driver keep the
interrupt raised.

The fix for the acknowledge of the RCS interrupt banks was sent on its
own:
https://lore.kernel.org/r/20261213-aries-spmi-rcs-ack-v2-1-0a761dabc0b8@yahoo.com
This series applies without it.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (3):
      spmi: mtk-pmif: Scan all RCS interrupt status registers
      dt-bindings: spmi: mtk,spmi-mtk-pmif: Add MT6983 and the RCS interrupt
      spmi: mtk-pmif: Add MT6983 support

 .../bindings/spmi/mtk,spmi-mtk-pmif.yaml           | 26 +++++++++++++++++++++
 drivers/spmi/spmi-mtk-pmif.c                       | 27 +++++++++-------------
 2 files changed, 37 insertions(+), 16 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-spmi-885ab32a965c

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

