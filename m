From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:26:48 +0400
Subject: [PATCH] spi: stm32-ospi: Fix runtime PM leak on resume error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-c25-v1-1-6630ecdf4660@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyNL3WKjAt1kI1Ndk5REy2QTi2RzY5MUJaDqgqLUtMwKsEnRsRB+cWl
 SVmpyCUi7Um0tABIDodNrAAAA
X-Change-ID: 20261129-s2p-c25-4da9c48c734d
To: Mark Brown <broonie@kernel.org>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Patrice Chotard <patrice.chotard@foss.st.com>
Cc: linux-spi@vger.kernel.org, linux-stm32@st-md-mailman.stormreply.com, 
 linux-arm-kernel@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937209; l=1249;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=KefyBHxRJmHCuMXgMGdcYc0MTKAwjNhH5S+mFor9Qec=;
 b=RwP+masvBr+noF1+QlWvH8vvh8ov7f9MkNaMyDIdLpfTe8E5wAAkqT3J+R9o1EJbQKxuCkwLL
 M6TGtGH1GYlAjbOdHFQ3uiQqOlrSDaqUUxMH00+dmXztfYJeWZrfh2B
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

stm32_ospi_resume() returns when reset_control_acquire() fails, after
pm_runtime_resume_and_get() has taken a reference. The reference is not
dropped, so each failed resume leaks one usage count.

Drop the reference on that error path.

Fixes: cf2c3eceb757 ("spi: stm32-ospi: Make usage of reset_control_acquire/release() API")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/spi/spi-stm32-ospi.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/spi/spi-stm32-ospi.c b/drivers/spi/spi-stm32-ospi.c
index fa0e8e83cb1b..21fe0fbc9cfa 100644
--- a/drivers/spi/spi-stm32-ospi.c
+++ b/drivers/spi/spi-stm32-ospi.c
@@ -1035,6 +1035,7 @@ static int stm32_ospi_resume(struct device *dev)
 	ret = reset_control_acquire(ospi->rstc);
 	if (ret) {
 		dev_err(dev, "Can not acquire reset\n");
+		pm_runtime_put_autosuspend(ospi->dev);
 		return ret;
 	}
 

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c25-4da9c48c734d

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

