From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Tue, 15 Dec 2026 13:51:46 +0200
Subject: [PATCH v3 7/7] arm64: dts: s32n79: route the NETC IEP18 MSIs to
 the MRU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-s32n79-mru-msi-v3-7-6a6aa759cdff@oss.nxp.com>
References: <20261215-b4-s32n79-mru-msi-v3-0-6a6aa759cdff@oss.nxp.com>
In-Reply-To: <20261215-b4-s32n79-mru-msi-v3-0-6a6aa759cdff@oss.nxp.com>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Jassi Brar <jassisinghbrar@gmail.com>, Thomas Gleixner <tglx@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Rob Herring <robh@kernel.org>, 
 Frank Li <Frank.Li@nxp.com>, Sascha Hauer <s.hauer@pengutronix.de>
Cc: echanude@redhat.com, imx@lists.linux.dev, devicetree@vger.kernel.org, 
 NXP S32 Linux Team <s32@nxp.com>, eballetb@redhat.com, 
 Fabio Estevam <festevam@gmail.com>, clizzi@redhat.com, 
 linux-arm-kernel@lists.infradead.org, ghennadi.procopciuc@oss.nxp.com, 
 Radu Rendec <radu@rendec.net>, linux-kernel@vger.kernel.org, 
 aruizrui@redhat.com, Pengutronix Kernel Team <kernel@pengutronix.de>
X-Mailer: b4 0.15.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797335516; l=1314;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=zf0/suDaIY7ooWX5VDlJpTd53kNm/m9vCy3OYc+c+rg=;
 b=72lTynylYyCeAPCrlMj5IpbbvcQqnzhVz2rpexWA9Itksapl1H+MZ5M02KMqjk+k5olEzS+T0
 db6riGVpojxBd0AlhWmanHMWmPp6LOTYeaFoeG1XI5HrkWKObkHm+Xo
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

Tested-by: Enric Balletbo i Serra <eballetb@redhat.com>
Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 arch/arm64/boot/dts/freescale/s32n79.dtsi | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/freescale/s32n79.dtsi b/arch/arm64/boot/dts/freescale/s32n79.dtsi
index c9800ce571aa..ec9bf351232b 100644
--- a/arch/arm64/boot/dts/freescale/s32n79.dtsi
+++ b/arch/arm64/boot/dts/freescale/s32n79.dtsi
@@ -234,7 +234,7 @@ netc_iep18: pcie@241200000 {
 			device_type = "pci";
 			bus-range = <0x0 0x0>;
 			iommu-map = <0x0 &smmu 0xc0000 0x100>;
-			msi-map = <0x0 &its 0xc0000 0x100>;
+			msi-parent = <&mru_msi>;
 			dma-coherent;
 			status = "disabled";
 

-- 
2.43.0

