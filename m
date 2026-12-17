From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Fri, 18 Dec 2026 03:14:51 +0900
Subject: [PATCH 1/2] memory: ti-aemif: Remove child devices on driver
 unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-memory-remove-children-v1-1-5c248f734472@gmail.com>
References: <20261218-memory-remove-children-v1-0-5c248f734472@gmail.com>
In-Reply-To: <20261218-memory-remove-children-v1-0-5c248f734472@gmail.com>
To: Santosh Shilimkar <ssantosh@kernel.org>, 
 Krzysztof Kozlowski <krzk@kernel.org>
Cc: linux-kernel@vger.kernel.org, Minase Ray <nemu1.2500.o.o@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797531290; l=1804;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=qkn0iNFkq/V0oI4+hvK4B52h2dlDvabCXD3K+NxZvFs=;
 b=E7eSDr+stzcuIzCSjiCMKCEsMFLTyV2da2gs68eeO/hCNudq4XJXIeSk7ACKQvBmUMdnFMyNL
 oyggFtYi7scC6cf8eBzTwxRG4T4Gxz3j2g3GXclJxXHSc6SfrwgaZtc
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver creates a device for everything connected to its chip
selects, but never removes them. After an unbind they keep running,
although the driver has released its clock and its data. davinci_nand
keeps a pointer to that data and passes it to aemif_set_cs_timings()
when it resets the chip, which is then a use-after-free.

Remove the devices first. of_platform_depopulate() cannot be used,
because the devices come from the chip select subnodes and not from the
node of the controller.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message. Tested in User Mode Linux with
emulated registers and a test driver in place of davinci_nand: KASAN
reports the use-after-free before this change and not after it. Not
tested on hardware.

Fixes: 5a7c81547c1d ("memory: ti-aemif: introduce AEMIF driver")
Cc: stable@vger.kernel.org # v6.12+
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/memory/ti-aemif.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/memory/ti-aemif.c b/drivers/memory/ti-aemif.c
index f9c901611..2cc83bf1c 100644
--- a/drivers/memory/ti-aemif.c
+++ b/drivers/memory/ti-aemif.c
@@ -429,8 +429,19 @@ static int aemif_probe(struct platform_device *pdev)
 	return 0;
 }
 
+static void aemif_remove(struct platform_device *pdev)
+{
+	/*
+	 * The devices were created from the chip select subnodes, so
+	 * of_platform_depopulate() would not find them.
+	 */
+	device_for_each_child_reverse(&pdev->dev, NULL,
+				      of_platform_device_destroy);
+}
+
 static struct platform_driver aemif_driver = {
 	.probe = aemif_probe,
+	.remove = aemif_remove,
 	.driver = {
 		.name = "ti-aemif",
 		.of_match_table = of_match_ptr(aemif_of_match),

-- 
2.53.0

