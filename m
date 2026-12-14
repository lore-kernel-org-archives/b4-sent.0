From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 00:31:46 +0100
Subject: [PATCH v2 2/2] arm: snapdragon: export kernel_addr_r_size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-dfu-alt-info-env-expand-v2-2-c3dd6447f5cd@protonmail.com>
References: <20261215-b4-dfu-alt-info-env-expand-v2-0-c3dd6447f5cd@protonmail.com>
In-Reply-To: <20261215-b4-dfu-alt-info-env-expand-v2-0-c3dd6447f5cd@protonmail.com>
To: u-boot@lists.u-boot-project.org, Sumit Garg <sumit.garg@kernel.org>, 
 u-boot-qcom@groups.io
Cc: Mattijs Korpershoek <mkorpershoek@kernel.org>, 
 Tom Rini <trini@konsulko.com>, Sean Anderson <sean.anderson@linux.dev>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Antony Kurniawan Soemardi <linux@smankusors.com>, 
 Petr Pavlata <petr@acrux.cz>, David Heidelberg <david@ixit.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, 
 Lukasz Majewski <lukma@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Balaji Selvanathan <balaji.selvanathan@oss.qualcomm.com>, 
 Michael Srba <Michael.Srba@seznam.cz>, Lukasz Majewski <lukma@nabladev.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797291126; l=1384;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=S7LtB67lALOV4x6qj/HYLgEhmIgYAV7MkF27YJbTtP8=;
 b=xB+Rd1AirUW9stMO1rj6KBvaVqeVhtJYlD3+1x6nchA2ms07tksQksfXF67aXIP0E7SMqnl3v
 +MvsCYO8vsaAqQl3YsgPKpZvGDO+xxDEv0c1n/VXNgGW4+f/C7EPuUu
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

board_late_init() allocates SZ_128M for kernel_addr_r but never
exported the size, only the address.

kernel_addr_r_size mirrors the existing kernel_comp_addr_r /
kernel_comp_size pairing already done for the compressed-kernel
buffer.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 arch/arm/mach-snapdragon/board.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/arch/arm/mach-snapdragon/board.c b/arch/arm/mach-snapdragon/board.c
index d100315387a..942907fb536 100644
--- a/arch/arm/mach-snapdragon/board.c
+++ b/arch/arm/mach-snapdragon/board.c
@@ -386,6 +386,7 @@ void __weak qcom_late_init(void)
 }
 
 #define KERNEL_COMP_SIZE	SZ_64M
+#define KERNEL_ADDR_SIZE	SZ_128M
 #ifdef CONFIG_FASTBOOT_BUF_SIZE
 #define FASTBOOT_BUF_SIZE CONFIG_FASTBOOT_BUF_SIZE
 #else
@@ -403,9 +404,10 @@ int board_late_init(void)
 	int ret;
 
 	/* We need to be fairly conservative here as we support boards with just 1G of TOTAL RAM */
-	status |= !lmb_alloc(SZ_128M, &addr) ?
+	status |= !lmb_alloc(KERNEL_ADDR_SIZE, &addr) ?
 		env_set_hex("loadaddr", addr) : 1;
 	status |= env_set_hex("kernel_addr_r", addr);
+	status |= env_set_hex("kernel_addr_r_size", KERNEL_ADDR_SIZE);
 	status |= !lmb_alloc(SZ_128M, &addr) ?
 		env_set_hex("ramdisk_addr_r", addr) : 1;
 	status |= !lmb_alloc(KERNEL_COMP_SIZE, &addr) ?

-- 
2.56.1

