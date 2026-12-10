From: Gleb Pesin <dormancygrace@gmail.com>
Date: Thu, 10 Dec 2026 16:11:47 +0000
Subject: [PATCH] MIPS: ralink: reset MT7620 network blocks on restart
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mt7620-restart-draft-20261208-v1-1-bab2a3112913@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/z3M0Q6CMAyF4VchvbZxNArqqxAvtlFkJk7TVUNCe
 Hc3iF7+Pc03Q2IJnOBSzSD8CSk8Y456V4Efbbwxhj43kKGmJnPCh7YNGRROakWxFzso/ldPx7Z
 2zp4PRJCNl/AQptXvrlunt7uz14KWD2cToxMb/VhOG7+PrBh5UlznHw/L8gV1ydsIsQAAAA==
X-Change-ID: 20261208-mt7620-restart-draft-20261208-c2571bba9422
To: John Crispin <john@phrozen.org>, 
 Sergio Paracuellos <sergio.paracuellos@gmail.com>, 
 Thomas Bogendoerfer <tsbogend@alpha.franken.de>
Cc: linux-mips@vger.kernel.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796919107; l=2702;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=krSXkFzopwS8Q9MX9c9OYTNALuGGxTi+4qTbsOG/df8=;
 b=VdwwMF49xsRmY4/6PQvo5zln1KeveQ5fw435+/QAxru4CUFx/UFT1j0zNbvjvQ8jidTDo6Ul6
 lrf6n0qB1UEAPjY8F5oGbF27BuoAnkzZ8aj2mqlPxLvylbp2PaJ9nrK
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT7620 system reset does not reliably return the frame engine to a
usable state when it is asserted on its own.  After a warm restart PDMA can
accept the first TX producer index update but never consume the descriptor,
leaving TX_CTX_IDX0 at 1 and TX_DTX_IDX0 at 0.

Assert the FE, ESW and PPE resets together with the system reset.  This
matches the state produced by a cold reset and prevents the stale network
blocks from surviving into the next kernel.

This was reproduced on an MT7620N rev 2 eco 6.  Repeated boots with the
existing system-only reset hit a NETDEV watchdog on the first packet, while
the combined reset restored both PDMA RX and TX.

MT7628 and MT7688 expose the same FE and ESW reset bits, but the failure
has not been reproduced or tested on those SoCs and their reset set does
not include the MT7620 PPE block.  Keep this recovery scoped to MT7620
until the same failure and required reset mask are verified there.

Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
A WE826-T2 (MT7620A rev 2 ECO 6) restarted into OpenWrt from each of
two kernel builds with this change. Both runs completed without a
power cycle. In each run the first WAN ping test after SSH returned
passed 10/10 to the router and 5/5 in the reverse direction.

The same reset sequence is used in the OpenWrt change below.
OpenAI Codex assisted with patch preparation and verification.

Link: https://github.com/openwrt/openwrt/pull/24724
---
 arch/mips/ralink/reset.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/arch/mips/ralink/reset.c b/arch/mips/ralink/reset.c
index 4875637ef469..c98a0de68b9d 100644
--- a/arch/mips/ralink/reset.c
+++ b/arch/mips/ralink/reset.c
@@ -18,18 +18,27 @@
 /* Reset Control */
 #define SYSC_REG_RESET_CTRL	0x034
 
+#define RSTCTL_RESET_PPE	BIT(31)
 #define RSTCTL_RESET_PCI	BIT(26)
+#define RSTCTL_RESET_ESW	BIT(23)
+#define RSTCTL_RESET_FE		BIT(21)
 #define RSTCTL_RESET_SYSTEM	BIT(0)
 
 static void ralink_restart(char *command)
 {
+	u32 reset = RSTCTL_RESET_SYSTEM;
+
 	if (IS_ENABLED(CONFIG_PCI)) {
 		rt_sysc_m32(0, RSTCTL_RESET_PCI, SYSC_REG_RESET_CTRL);
 		mdelay(50);
 	}
 
 	local_irq_disable();
-	rt_sysc_w32(RSTCTL_RESET_SYSTEM, SYSC_REG_RESET_CTRL);
+	if (ralink_soc == MT762X_SOC_MT7620A ||
+	    ralink_soc == MT762X_SOC_MT7620N)
+		reset |= RSTCTL_RESET_PPE | RSTCTL_RESET_ESW | RSTCTL_RESET_FE;
+
+	rt_sysc_w32(reset, SYSC_REG_RESET_CTRL);
 	unreachable();
 }
 

---
base-commit: 32f501970f1d0449b2f30e037de77afc8adc0689
change-id: 20261208-mt7620-restart-draft-20261208-c2571bba9422

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

