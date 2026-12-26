From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:47:51 +0000
Subject: [PATCH 1/2] dt-bindings: ufs: samsung,exynos-ufs: Add
 samsung,exynos7420-ufs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-scsi-ufs-exynos7420-v1-1-558d7df577f3@gmail.com>
References: <20261226-scsi-ufs-exynos7420-v1-0-558d7df577f3@gmail.com>
In-Reply-To: <20261226-scsi-ufs-exynos7420-v1-0-558d7df577f3@gmail.com>
To: krzk+dt@kernel.org, robh@kernel.org, 
 James.Bottomley@HansenPartnership.com, mkp@kernel.org, conor+dt@kernel.org, 
 peter.griffin@linaro.org, alim.akhtar@samsung.com
Cc: linux-scsi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, beanhuo@micron.com, 
 stanleyjhu@google.com, devicetree@vger.kernel.org, bvanassche@acm.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285670; l=1267;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=TLiRI9HxipgWVs4s5qBpK5HahosN4ZMzxYq/qbBbs/I=;
 b=7VgokHGpUyZoCBnUtBw2U1iI/JwEIPWAQ7rPFfRF9y4yQt+qu++pbKSSiXHidEUHD9bSUeKo+
 E4iONfEPM5kAXL+9q1NvYPw9TFlqzPL1S5tBE3rL9yBU5CkLYgEwY2t
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add compatible string for the Samsung Exynos7420 UFS host controller.

On Exynos7420, the UFS protector (UFSP) register block is owned by
firmware and must be configured via Exynos SIP SMC calls rather than
direct non-secure MMIO accesses. Therefore, samsung,exynos7420-ufs is
added as a standalone compatible without a samsung,exynos7-ufs fallback
to prevent older kernels from accessing UFSP directly.

The existing clock (2 items: core_clk, sclk_unipro_main), reg-names,
and phy constraints already match Exynos7420.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 Documentation/devicetree/bindings/ufs/samsung,exynos-ufs.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/ufs/samsung,exynos-ufs.yaml b/Documentation/devicetree/bindings/ufs/samsung,exynos-ufs.yaml
index 710ce49..e6994ba 100644
--- a/Documentation/devicetree/bindings/ufs/samsung,exynos-ufs.yaml
+++ b/Documentation/devicetree/bindings/ufs/samsung,exynos-ufs.yaml
@@ -17,6 +17,7 @@ properties:
     enum:
       - google,gs101-ufs
       - samsung,exynos7-ufs
+      - samsung,exynos7420-ufs
       - samsung,exynosautov9-ufs
       - samsung,exynosautov9-ufs-vh
       - samsung,exynosautov920-ufs

-- 
2.98.0

