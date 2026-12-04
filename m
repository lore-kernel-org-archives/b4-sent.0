From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Fri, 04 Dec 2026 14:56:51 +0200
Subject: [PATCH 6/6] arm64: dts: s32n79: route the NETC IEP18 MSIs to the
 MRU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-b4-s32n79-mru-msi-v1-6-e66f9b0dfa79@oss.nxp.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796389049; l=1268;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=HMqhsDKiS60iUPP0jbpl0xeDd6OG9/exQkfY5acN//g=;
 b=Ov3OwTOF/Z9PjvTl7IrkRMdNTtC9YTNLXXFD/J1lSurTkp0WhWqCLuLdpO/LaTN/t4kKLVVxM
 lSAf8daPOIKDVqNlsjuLVNW38wYY7RCbZ3NGWWoHkG9CKg8h+stQ+eC
X-Developer-Key: i=ghennadi.procopciuc@oss.nxp.com; a=ed25519;
 pk=hNLk4ZpONFOVJg3NdDWRU2LtaL+HBg4W2I1KU0+XBmo=
X-Endpoint-Received: by B4 Relay for ghennadi.procopciuc@oss.nxp.com/20261113 with auth_id=1509
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On S32N79, a hardware erratum prevents the MSI writes of the NETC
endpoints from being translated by the GIC ITS, so their interrupts never
fire.

Replace the msi-map of the NETC IEP18 bus, which points to the ITS, with
an msi-parent that points to the MRU MSI controller. The MRU does not use
the requester ID, so no RID translation is needed. msi-parent also lets
fw_devlink order the probe of the host bridge after the MRU, which it
does not do for msi-map. The iommu-map is kept, because the MRU driver
maps the mailbox pages through the SMMU.

Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 arch/arm64/boot/dts/freescale/s32n79.dtsi | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/freescale/s32n79.dtsi b/arch/arm64/boot/dts/freescale/s32n79.dtsi
index 7a26688d3538..15c0591919fa 100644
--- a/arch/arm64/boot/dts/freescale/s32n79.dtsi
+++ b/arch/arm64/boot/dts/freescale/s32n79.dtsi
@@ -167,7 +167,7 @@ netc_iep18: pcie@241200000 {
 			device_type = "pci";
 			bus-range = <0x0 0x0>;
 			iommu-map = <0x0 &smmu 0xc0000 0x100>;
-			msi-map = <0x0 &its 0xc0000 0x100>;
+			msi-parent = <&mru_msi_controller>;
 			dma-coherent;
 			status = "disabled";
 

-- 
2.43.0

