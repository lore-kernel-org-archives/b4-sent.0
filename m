From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:47 +0530
Subject: [PATCH 5/6] pmdomain: mediatek: Allow ten bus protection steps per
 domain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-pmdomain-v1-5-325880e0685d@yahoo.com>
References: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
In-Reply-To: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-pm@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150822; l=965;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=t/rwD5NvDplo9flbBXHkHv5V9gE4ZGpLS8hz2wxO958=;
 b=9sqq7XJlBkcs1yvmrskpESSl7OCZL2WZ4Hv+yUnZpfiusdMYcMdZ2tgtd36Tw/VmR0CEvzxLZ
 MKKKe5iGLjpBk7dHr9YfRxhKQhqTGBATNlGq0QtLzYlt1QwuMbtZfQH
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 multimedia infrastructure domain needs ten bus protection
steps, over the INFRACFG_AO multimedia, infrastructure and EMI banks,
three more than SPM_MAX_BUS_PROT_DATA allows. Raise it to 10.

The bus protection loops skip unused entries, so the domains of the
other SoCs are not affected.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/pmdomain/mediatek/mtk-pm-domains.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.h b/drivers/pmdomain/mediatek/mtk-pm-domains.h
index 1abc49a9bab5..ef321e3a9862 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.h
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.h
@@ -52,7 +52,7 @@
 #define PWR_STATUS_AUDIO		BIT(24)
 #define PWR_STATUS_USB			BIT(25)
 
-#define SPM_MAX_BUS_PROT_DATA		7
+#define SPM_MAX_BUS_PROT_DATA		10
 
 enum scpsys_bus_prot_flags {
 	BUS_PROT_REG_UPDATE = BIT(1),

-- 
2.56.1

