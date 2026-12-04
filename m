From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Fri, 04 Dec 2026 14:56:48 +0200
Subject: [PATCH 3/6] MAINTAINERS: Add entry for NXP S32N79 MRU MSI
 controller driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-b4-s32n79-mru-msi-v1-3-e66f9b0dfa79@oss.nxp.com>
References: <20261204-b4-s32n79-mru-msi-v1-0-e66f9b0dfa79@oss.nxp.com>
In-Reply-To: <20261204-b4-s32n79-mru-msi-v1-0-e66f9b0dfa79@oss.nxp.com>
To: Thomas Gleixner <tglx@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Sascha Hauer <s.hauer@pengutronix.de>, Rob Herring <robh@kernel.org>, 
 Frank Li <Frank.Li@nxp.com>, Conor Dooley <conor+dt@kernel.org>
Cc: Pengutronix Kernel Team <kernel@pengutronix.de>, imx@lists.linux.dev, 
 devicetree@vger.kernel.org, NXP S32 Linux Team <s32@nxp.com>, 
 linux-kernel@vger.kernel.org, Fabio Estevam <festevam@gmail.com>, 
 Radu Rendec <radu@rendec.net>, linux-arm-kernel@lists.infradead.org, 
 echanude@redhat.com, clizzi@redhat.com, aruizrui@redhat.com, 
 ghennadi.procopciuc@oss.nxp.com, eballetb@redhat.com
X-Mailer: b4 0.15.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796389049; l=988;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=ysf/E5Rewp3q+zPJ5qlmvr+yMHQG5WnF2t70LhIMH4k=;
 b=Cs3TCIBzs8eO+EwrDl+m5cixyFTDAT34jUwjTY+oJ3tDF2RWxJ9kPsPpn8Vmd6f9S03Wdzd+z
 CuljHLVygGtA33g1olCZLYvdk4BlvnC3VqKro6KtkHZS70SkOib8AIA
X-Developer-Key: i=ghennadi.procopciuc@oss.nxp.com; a=ed25519;
 pk=hNLk4ZpONFOVJg3NdDWRU2LtaL+HBg4W2I1KU0+XBmo=
X-Endpoint-Received: by B4 Relay for ghennadi.procopciuc@oss.nxp.com/20261113 with auth_id=1509
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a MAINTAINERS entry for the NXP S32N79 MRU MSI controller driver and
its devicetree binding.

Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 MAINTAINERS | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 05b2d9e36b6d..460891cd8e4e 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -20397,6 +20397,15 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/extcon/extcon-ptn5150.yaml
 F:	drivers/extcon/extcon-ptn5150.c
 
+NXP S32N79 MRU MSI CONTROLLER DRIVER
+M:	Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
+R:	NXP S32 Linux Team <s32@nxp.com>
+L:	imx@lists.linux.dev
+L:	linux-arm-kernel@lists.infradead.org (moderated for non-subscribers)
+S:	Maintained
+F:	Documentation/devicetree/bindings/interrupt-controller/nxp,s32n79-mru-msi.yaml
+F:	drivers/irqchip/irq-mru-msi.c
+
 NXP SGTL5000 DRIVER
 M:	Fabio Estevam <festevam@gmail.com>
 L:	linux-sound@vger.kernel.org

-- 
2.43.0

