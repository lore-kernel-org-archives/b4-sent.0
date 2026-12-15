From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Tue, 15 Dec 2026 13:51:45 +0200
Subject: [PATCH v3 6/7] arm64: dts: s32n79-rdb: enable the MRU MSI
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-s32n79-mru-msi-v3-6-6a6aa759cdff@oss.nxp.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797335516; l=1191;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=eHJ8+FUSP723+qfbElDPyerM+cFEnMYhBQNQOp5xpeE=;
 b=X9rXtX6k/sWbI/tUkzjvQwckIt2NOQMhSt372Jig+pbDoIDsmpD2P5BK1fgc1HyBQqDIG8SH4
 Bt0k9YgYK7IAfH1nUn41DyeLBw8+tlq7O0Wr4uUu9kM4amlQdRZPK5h
X-Developer-Key: i=ghennadi.procopciuc@oss.nxp.com; a=ed25519;
 pk=hNLk4ZpONFOVJg3NdDWRU2LtaL+HBg4W2I1KU0+XBmo=
X-Endpoint-Received: by B4 Relay for ghennadi.procopciuc@oss.nxp.com/20261113 with auth_id=1509
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the MRU MSI controller and its eight MRU instances on the
S32N79-RDB. The board uses them for the MSIs of its NETC endpoints.

Tested-by: Enric Balletbo i Serra <eballetb@redhat.com>
Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 arch/arm64/boot/dts/freescale/s32n79-rdb.dts | 36 ++++++++++++++++++++++++++++
 1 file changed, 36 insertions(+)

diff --git a/arch/arm64/boot/dts/freescale/s32n79-rdb.dts b/arch/arm64/boot/dts/freescale/s32n79-rdb.dts
index 897ba24ac03a..1a679079c0ed 100644
--- a/arch/arm64/boot/dts/freescale/s32n79-rdb.dts
+++ b/arch/arm64/boot/dts/freescale/s32n79-rdb.dts
@@ -47,6 +47,42 @@ &irqsteer_coss {
 	status = "okay";
 };
 
+&mru_msi {
+	status = "okay";
+
+	mailbox@0 {
+		status = "okay";
+	};
+
+	mailbox@40000 {
+		status = "okay";
+	};
+
+	mailbox@80000 {
+		status = "okay";
+	};
+
+	mailbox@c0000 {
+		status = "okay";
+	};
+
+	mailbox@1000000 {
+		status = "okay";
+	};
+
+	mailbox@1040000 {
+		status = "okay";
+	};
+
+	mailbox@1080000 {
+		status = "okay";
+	};
+
+	mailbox@10c0000 {
+		status = "okay";
+	};
+};
+
 &uart0 {
 	status = "okay";
 };

-- 
2.43.0

