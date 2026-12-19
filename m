From: =?utf-8?q?Jakub_Znamen=C3=A1=C4=8Dek?= <znamenacekjakub@gmail.com>
To: u-boot@lists.u-boot-project.org
Cc: venkyada@qti.qualcomm.com, trini@konsulko.com, 
 ilias.apalodimas@linaro.org
Subject: [PATCH] arm64: gic: follow the GIC-600 redistributor power-up
 sequence
Date: Sat, 19 Dec 2026 09:45:17 +0100
Message-ID: <179766991709.31481.15029772317432907323@gmail.com>
MIME-Version: 1.0
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797669917; l=3600;
 i=znamenacekjakub@gmail.com; s=opendot20261219; h=from:subject:message-id;
 bh=AYf65wZcPMNRotfLjGEVWRt1bVErMV2u/Tpq1DoNmQI=;
 b=E2LaQi7//lb5OsoZ63O+aXaCKWM9s30kCdlMEJHIDeVJ28qWJZ8M3g2YAiKvcw4C+NWA0MMac
 ALaYjVdPxUWBwoMSdYxCWB700ks0sOt98yCH+kn+gXN+5N02Ta2U2MN
X-Developer-Key: i=znamenacekjakub@gmail.com; a=ed25519;
 pk=DMjWCmBB2hEk+Z0azd7cbdXJWFRDIs8i7cg/Pm/8kvo=
X-Endpoint-Received: by B4 Relay for znamenacekjakub@gmail.com/opendot20261219 with auth_id=1929
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

gic_init_secure_percpu() requests redistributor power-up and then polls
bit 1 of GICR_PWRR. Bit 1 is RDAG, a write-only bit that selects whether
a request applies to the whole redistributor group. Its read value says
nothing about the power state. The power-down status is RDPD, bit 0.

Polling RDPD alone is not enough either. The GIC ignores an RDPD write
made while the group is in transition (RDGPD != RDGPO) if the new value
does not match RDGPD. A power-up request issued while the group is
powering down is therefore dropped, and a loop that writes once and
then polls can wait forever.

Implement the power-on sequence from the Arm CoreLink GIC-600 TRM
(100336, r1p6, "Redistributor power management" and Table 4-26): wait
until RDGPD equals RDGPO, write zero to GICR_PWRR (RDPD = 0, RDAG = 0)
for this core, and repeat both steps until RDPD reads as zero. Only
then continue to GICR_WAKER.

This matches gic600_pwr_on() in TF-A, drivers/arm/gic/v3/gic-x00.c at
87cc23006627. As before, the loop has no timeout.

Fixes: c6a13f3d6f07 ("arm64: gic: Add power up sequence for GIC-600")
Signed-off-by: Jakub Znamenáček <znamenacekjakub@gmail.com>
---
This patch was prepared with AI assistance. The register sequence was
checked against the GIC-600 TRM and TF-A sources cited above.

It has not been tested on hardware. Testing so far:

- Applies cleanly to main, next and v2026.10.
- Builds with xilinx_versal_net_mini_defconfig and
  amd_versal2_mini_defconfig. For SC598 the GIC objects compiled, but
  the full image was not produced because the ADI ldr tool was missing.
- The new loop was run in an instruction-level emulation of the built
  Versal2 code with scripted GICR_PWRR values. It completes when a
  request is ignored during a group transition, and still spins if the
  group never leaves the transition. This does not model real hardware
  timing.

Testing on GIC-600 hardware, such as Versal NET or SC5xx, would be
appreciated.

 arch/arm/include/asm/gic.h |  3 +++
 arch/arm/lib/gic_64.S      | 12 ++++++++----
 2 files changed, 11 insertions(+), 4 deletions(-)

diff --git a/arch/arm/include/asm/gic.h b/arch/arm/include/asm/gic.h
index fb64ba07..307f11c1 100644
--- a/arch/arm/include/asm/gic.h
+++ b/arch/arm/include/asm/gic.h
@@ -58,6 +58,9 @@
 #define GICR_STATUSR		0x0010
 #define GICR_WAKER		0x0014
 #define GICR_PWRR              0x0024
+#define GICR_PWRR_RDPD_SHIFT	0
+#define GICR_PWRR_RDGPD_SHIFT	2
+#define GICR_PWRR_RDGPO_SHIFT	3
 #define GICR_SETLPIR		0x0040
 #define GICR_CLRLPIR		0x0048
 #define GICR_SEIR		0x0068
diff --git a/arch/arm/lib/gic_64.S b/arch/arm/lib/gic_64.S
index 7fa48648..dd6e24c1 100644
--- a/arch/arm/lib/gic_64.S
+++ b/arch/arm/lib/gic_64.S
@@ -94,10 +94,14 @@ ENTRY(gic_init_secure_percpu)
 
 2:
 #if defined(CONFIG_GICV3_SUPPORT_GIC600)
-        mov     w10, #0x0               /* Power on redistributor */
-        str     w10, [x9, GICR_PWRR]
-5:      ldr     w10, [x9, GICR_PWRR]    /* Wait until the power on state is reflected */
-        tbnz    w10, #1, 5b             /* If RDPD == 0 then powered on */
+4:	ldr	w10, [x9, GICR_PWRR]	/* Wait until RDGPD == RDGPO */
+	ubfx	w11, w10, #GICR_PWRR_RDGPD_SHIFT, #1
+	ubfx	w10, w10, #GICR_PWRR_RDGPO_SHIFT, #1
+	cmp	w10, w11
+	b.ne	4b
+	str	wzr, [x9, GICR_PWRR]	/* Power on redistributor */
+	ldr	w10, [x9, GICR_PWRR]
+	tbnz	w10, #GICR_PWRR_RDPD_SHIFT, 4b	/* Retry until RDPD == 0 */
 #endif
 
 	/* x9: ReDistributor Base Address of Current CPU */

base-commit: 901903cd41243df6d3c0a724cfe50d504e87ec3b
