From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH v2 0/2] watchdog: mtk_wdt: Add MT6983
Date: Sun, 13 Dec 2026 22:20:26 +0530
Message-Id: <20261213-aries-wdt-v2-0-8c7bb9d40275@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NSw7CIBQAr9K8tRjA2rSuvIfpgs+rYGJpANGm4
 e5C3bqcZDKzQUBvMcCl2cBjssG6uQA/NKCMmO9IrC4MnPKOcXYiourkrSNhtJdIEdvzQKH4i8f
 JfvbWbfxxeMkHqlgD1TA2ROfXfZZY9f51EyOMaBzaqRcdSkGvqzDOHZV7wphz/gLfN5sStAAAA
 A==
X-Change-ID: 20261213-aries-wdt-108be0ee4590
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-watchdog@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180626; l=1303;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=e+oqNRuWxPAIgXjuEu/Ob5e1E5DpaE6ljDv63Cft2Mk=;
 b=RVi0yU385lpBsZRyedLy8eVbzox2uBlbrSxNwRlVnpzfsVjvLluWWvWrazU7r5WiQe3bG10It
 te9VvBQmcqlBlfZ534cYvTwy5Zbtm+xRqj3BV/rajwz+/qWynmF5Ssv
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the watchdog of the MediaTek MT6983 (Dimensity 9000), as found on
the OnePlus Pad. v1 only added a compatible with the MT6589 fallback,
but the TOPRGU reset layout of the MT6983 isn't known to match the
MT6589 one, so it is now a standalone compatible like the MT6895 one,
with a driver match and no reset controller.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Changes in v2:
- Standalone compatible instead of the mediatek,mt6589-wdt fallback,
  like MT6895 (Roman).
- New patch 2/2: driver match for mediatek,mt6983-wdt, without reset
  data.
- Link to v1: https://patch.msgid.link/20261213-aries-wdt-v1-1-de94f8a6eba0@yahoo.com

---
Venkat Yadlapati (2):
      dt-bindings: watchdog: mediatek,mtk-wdt: Add MT6983
      watchdog: mtk_wdt: Add MT6983 support

 Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml | 1 +
 drivers/watchdog/mtk_wdt.c                                       | 1 +
 2 files changed, 2 insertions(+)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-wdt-108be0ee4590

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

