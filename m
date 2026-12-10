From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Thu, 10 Dec 2026 13:56:48 +0200
Subject: [PATCH v2 4/7] MAINTAINERS: Add entry for NXP S32N79 MRU MSI
 controller driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-s32n79-mru-msi-v2-4-1a6a67d990c8@oss.nxp.com>
References: <20261210-b4-s32n79-mru-msi-v2-0-1a6a67d990c8@oss.nxp.com>
In-Reply-To: <20261210-b4-s32n79-mru-msi-v2-0-1a6a67d990c8@oss.nxp.com>
To: Conor Dooley <conor+dt@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Jassi Brar <jassisinghbrar@gmail.com>, Frank Li <Frank.Li@nxp.com>, 
 Rob Herring <robh@kernel.org>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: echanude@redhat.com, aruizrui@redhat.com, Radu Rendec <radu@rendec.net>, 
 ghennadi.procopciuc@oss.nxp.com, clizzi@redhat.com, 
 NXP S32 Linux Team <s32@nxp.com>, linux-kernel@vger.kernel.org, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, 
 Fabio Estevam <festevam@gmail.com>, linux-arm-kernel@lists.infradead.org, 
 eballetb@redhat.com, devicetree@vger.kernel.org, imx@lists.linux.dev
X-Mailer: b4 0.15.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903817; l=1137;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=TGWSHsjcNvwvVF58e0FF3Sb/Hu0aQy6wZkw8vUJoYwI=;
 b=AcDTia+DWbApyxilEj61zRsPOt+mHjcScqIasAMilrspqmQ8frAP3MjYixkBrnmLdEV8grsW1
 VpLvYKorxJjBs1IsnBhLeBwAxosG5vTuUJQOiJDLHhL5LGHcmmgrRGi
X-Developer-Key: i=ghennadi.procopciuc@oss.nxp.com; a=ed25519;
 pk=hNLk4ZpONFOVJg3NdDWRU2LtaL+HBg4W2I1KU0+XBmo=
X-Endpoint-Received: by B4 Relay for ghennadi.procopciuc@oss.nxp.com/20261113 with auth_id=1509
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a MAINTAINERS entry for the NXP S32N79 MRU MSI controller driver and
its devicetree bindings, the MRU MSI controller binding and the MRU
binding that its child nodes use.

Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 MAINTAINERS | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 05b2d9e36b6d..5c7a6a0d9503 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -20397,6 +20397,16 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/extcon/extcon-ptn5150.yaml
 F:	drivers/extcon/extcon-ptn5150.c
 
+NXP S32N79 MRU MSI CONTROLLER DRIVER
+M:	Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
+R:	NXP S32 Linux Team <s32@nxp.com>
+L:	imx@lists.linux.dev
+L:	linux-arm-kernel@lists.infradead.org (moderated for non-subscribers)
+S:	Maintained
+F:	Documentation/devicetree/bindings/interrupt-controller/nxp,s32n79-mru-msi.yaml
+F:	Documentation/devicetree/bindings/mailbox/nxp,s32n79-mru.yaml
+F:	drivers/irqchip/irq-mru-msi.c
+
 NXP SGTL5000 DRIVER
 M:	Fabio Estevam <festevam@gmail.com>
 L:	linux-sound@vger.kernel.org

-- 
2.43.0

