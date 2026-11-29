From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:30:49 +0400
Subject: [PATCH] hwrng: cavium - Unregister the hwrng before unmapping the
 PF registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d89-v1-1-256a5d97ba5c@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRIVKuIhatDsYC6SAScXfF8
 kv+9y4QCkwCdXJBoIOFlzlCpwl0o50HUuyjATMstcZKCa7Km0oVxhtnrMUsR4j1Gqjn83tq2t+
 yu4m67Z3DfT+uVemdawAAAA==
X-Change-ID: 20261129-s2p-d89-48d8b8aa2032
To: Olivia Mackall <olivia@selenic.com>, 
 Herbert Xu <herbert@gondor.apana.org.au>, 
 Sunil Goutham <sgoutham@marvell.com>
Cc: linux-crypto@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937454; l=1484;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=UYwdQCpXtYxErksuBol9+gCQD4kTeq2PUsY8Wtb6Vm0=;
 b=POwALCql0IeBX746iCAo3knvYt5dfD0ZG9IZrybNVVN/VmjH8/aNlzyvvU60jv4RXen5YxmSG
 25PvMaiS297C/XGhUBJGrMF1MsLDYp979nYbzYIIFyoagskzEPYmGKM
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cavium_rng_remove_vf() unmaps the PF register window, but the hwrng was
registered with devm_hwrng_register() and stays registered until devres
runs after remove() returns. A read from the hwrng kthread or from
/dev/hwrng in that window calls check_rng_health(), which does readq()
on the unmapped pf_regbase.

Unregister the hwrng in remove() before the PF registers are unmapped.

Fixes: 680efb33546b ("hwrng: cavium - Check health status while reading random data")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/char/hw_random/cavium-rng-vf.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/char/hw_random/cavium-rng-vf.c b/drivers/char/hw_random/cavium-rng-vf.c
index 14eb74a70f89..dd4820fc5fab 100644
--- a/drivers/char/hw_random/cavium-rng-vf.c
+++ b/drivers/char/hw_random/cavium-rng-vf.c
@@ -248,6 +248,8 @@ static void cavium_rng_remove_vf(struct pci_dev *pdev)
 	struct cavium_rng *rng;
 
 	rng = pci_get_drvdata(pdev);
+	/* Stop hwrng reads before the PF registers go away. */
+	devm_hwrng_unregister(&pdev->dev, &rng->ops);
 	iounmap(rng->pf_regbase);
 }
 

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d89-48d8b8aa2032

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

