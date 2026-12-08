From: Mingjie Shen <shen497@purdue.edu>
Date: Tue, 08 Dec 2026 01:35:41 -0500
Subject: [PATCH] MIPS: OCTEON: irq: Use %pOFn for the CIB node name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-octeon-irq-pofn-v1-1-ce1ef7ad6c20@purdue.edu>
X-B4-Tracking: v=1; b=H4sIADylF2sC/yXMTQ5AMBBA4avIrE3Slvi7ilhQg7FoaRGJuLti+
 S3eu8CTY/JQRRc4OtizNQEyjkBPrRkJuQ8GJVQmlSjQ6o2sQXYrLnYwmCupqczTIhElhGpxNPD
 5Hevmt9+7mfT2buC+H3J8qAVzAAAA
X-Change-ID: 20261208-octeon-irq-pofn-721ce9748309
To: Thomas Bogendoerfer <tsbogend@alpha.franken.de>
Cc: linux-mips@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Mingjie Shen <shen497@purdue.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796711754; l=1215;
 i=shen497@purdue.edu; s=20261208; h=from:subject:message-id;
 bh=xrXy/zWzjFFQ98EytxZd7l/sq9Ahl2RTo4YLGgOKUYk=;
 b=oYb70WsheWMJZeB/heW24MU8DChPLaqgJkxlPGjhdyBOZYHs0ZocOQn/aO1OfO/mGNJG7C1Re
 5Dd0ScIrD4iC14G1xrti5bYDjuM/yfkZVpeBjRT6j2jpYcFX+Z4y2oV
X-Developer-Key: i=shen497@purdue.edu; a=ed25519;
 pk=rs2rPQlpawFh2T+3EKQj3jd+QRFMHIBWwdxiQd1iiCA=
X-Endpoint-Received: by B4 Relay for shen497@purdue.edu/20261208 with auth_id=1790
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 9475e90f024a ("MIPS: Convert to using %pOFn instead of
device_node.name") converted the messages in this file that print a
node name to %pOFn, but missed the one in octeon_irq_cib_map(), which
still prints irq_domain_get_of_node(d)->name with %s. Convert it too.

Signed-off-by: Mingjie Shen <shen497@purdue.edu>
---
 arch/mips/cavium-octeon/octeon-irq.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/mips/cavium-octeon/octeon-irq.c b/arch/mips/cavium-octeon/octeon-irq.c
index 900cda918a9a..edd2277d6f25 100644
--- a/arch/mips/cavium-octeon/octeon-irq.c
+++ b/arch/mips/cavium-octeon/octeon-irq.c
@@ -2218,8 +2218,8 @@ static int octeon_irq_cib_map(struct irq_domain *d,
 	struct octeon_irq_cib_chip_data *cd;
 
 	if (hw >= host_data->max_bits) {
-		pr_err("ERROR: %s mapping %u is too big!\n",
-		       irq_domain_get_of_node(d)->name, (unsigned)hw);
+		pr_err("ERROR: %pOFn mapping %u is too big!\n",
+		       irq_domain_get_of_node(d), (unsigned)hw);
 		return -EINVAL;
 	}
 

---
base-commit: da9099470a6f50142bdeecec6cd8922e58286fa3
change-id: 20261208-octeon-irq-pofn-721ce9748309

Best regards,
--  
Mingjie Shen <shen497@purdue.edu>

