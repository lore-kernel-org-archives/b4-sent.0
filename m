From: Long Zhao <longzhao@ambarella.com>
Date: Thu, 03 Dec 2026 12:35:17 +0800
Subject: [PATCH v2 3/3] MAINTAINERS: add Ambarella I2C controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-cv75-i2c-v2-3-8ed4bb03c85d@ambarella.com>
References: <20261203-cv75-i2c-v2-0-8ed4bb03c85d@ambarella.com>
In-Reply-To: <20261203-cv75-i2c-v2-0-8ed4bb03c85d@ambarella.com>
To: Andi Shyti <andi.shyti@kernel.org>, linux-i2c@vger.kernel.org
Cc: Long Zhao <zl020895@163.com>, linux-kernel@vger.kernel.org, 
 Long Zhao <longzhao@ambarella.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796272537; l=848;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=QgjR0vWSkr/tSgR/0gJrgFU67FAg61111HS6yjv9Flw=;
 b=HPArCgEePpHifjAqGLfLLAGZWK3Ny16M+LGmlIWXqJXOSwRdCYSFB5kLrirbGKbCONPNSjQVp
 erFU/5yOBGWAN14cUMCJ6lA8YoMtuE8lgbMGi9xT+DSAziH2UCUlzRM
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a Maintained entry for the Ambarella I2C binding and driver.

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
 MAINTAINERS | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 803b60ad628f..3263bc179ae4 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -1017,6 +1017,13 @@ Q:	https://patchwork.kernel.org/project/linux-rdma/list/
 F:	drivers/infiniband/hw/efa/
 F:	include/uapi/rdma/efa-abi.h
 
+AMBARELLA I2C CONTROLLER DRIVER
+M:	Long Zhao <longzhao@ambarella.com>
+L:	linux-i2c@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/i2c/ambarella,cv75-i2c.yaml
+F:	drivers/i2c/busses/i2c-ambarella.c
+
 AMD 3D V-CACHE PERFORMANCE OPTIMIZER DRIVER
 M:	Basavaraj Natikar <Basavaraj.Natikar@amd.com>
 R:	Mario Limonciello <mario.limonciello@amd.com>

-- 
2.34.1

